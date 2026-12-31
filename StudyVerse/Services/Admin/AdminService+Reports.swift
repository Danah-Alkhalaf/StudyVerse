//  Reported-content moderation (reports/{id} documents that have a "type" field).
//
//  Firestore fields the admin WRITES here:
//    reports/{id}.status          "inReview" (Investigate / Escalate / Reopen / first action)
//                                 or "closed" (Dismiss / Resolve). AdminService.contentStatus maps these
//                                 to In Review / Closed, so the "new reports" count still works.
//    reports/{id}.severity        "high" (Escalate)
//    reports/{id}.escalated       true (Escalate)
//    reports/{id}.resolution      "dismissed" | "actioned"
//    reports/{id}.adminNote       optional text
//    reports/{id}.resolvedBy      admin uid
//    reports/{id}.resolvedByName  admin display name
//    reports/{id}.resolvedAt      server timestamp
//                                 (resolution / resolvedBy / resolvedByName / resolvedAt are
//                                 removed again by Reopen)
//    reports/{id}.actionsTaken    array of strings, e.g. "Deleted message", "Warned user"
//                                 (added one by one; each action and its note on the report
//                                 are saved together in one batch)
//    reports/{id}.updatedAt       server timestamp
//    users/{uid}.warningCount     incremented by 1 (Warn user)
//    users/{uid}.lastWarnedAt     server timestamp
//    users/{uid}/notifications/{id}  one in-app notification for the warned user (Warn user),
//                                 same fields as the chat notifications; written after the
//                                 warning is saved and best-effort, so it can't undo the warning
//    users/{uid}.status           "suspended" (Deactivate user)
//    chats/{chatId}/messages/{messageId}   deleted (Delete message)
//
//  Every write needs the Moderate Content permission (AdminService+Permissions.swift).

import Foundation
import FirebaseAuth
import FirebaseFirestore

/// One message of a reported chat, read on demand for the detail view.
struct AdminChatMessage: Identifiable, Hashable, Sendable {
    let id: String
    let senderId: String
    let text: String
    let hasAttachment: Bool
    let sentAt: Date?
}

extension AdminService {
    private var moderationDB: Firestore { Firestore.firestore() }

    // MARK: - Reading

    /// The latest messages of a chat (newest first). Used for group reports, where the
    /// report stores the chat id but not one specific message.
    func recentMessages(chatId: String, limit: Int = 30) async throws -> [AdminChatMessage] {
        do {
            let snapshot = try await moderationDB.collection("chats").document(chatId)
                .collection("messages")
                .order(by: "timestamp", descending: true)
                .limit(to: limit)
                .getDocuments()
            return snapshot.documents.map { doc in
                let data = doc.data()
                // older messages have attachmentURL, newer ones an "attachment" map (ChatAttachment)
                let attachmentURL = (data["attachmentURL"] as? String) ?? ""
                let hasAttachmentMap = data["attachment"] is [String: Any]
                return AdminChatMessage(
                    id: doc.documentID,
                    senderId: data["senderId"] as? String ?? "",
                    text: data["text"] as? String ?? "",
                    hasAttachment: !attachmentURL.isEmpty || hasAttachmentMap,
                    sentAt: (data["timestamp"] as? Timestamp)?.dateValue()
                )
            }
        } catch {
            throw moderationError(error)
        }
    }

    // MARK: - Writing

    /// Deletes one message (ChatService has no per-message delete; it hard-deletes
    /// message documents when a group is deleted, so this does the same for one).
    /// The deletion and the "Deleted message" note on the report are saved together.
    func deleteMessage(chatId: String, messageId: String, reportId: String, markInReview: Bool) async throws {
        try requirePermission(.moderateContent)
        let batch = moderationDB.batch()
        batch.deleteDocument(moderationDB.collection("chats").document(chatId)
            .collection("messages").document(messageId))
        addReportAction(to: batch, reportId: reportId, action: ReportAction.deletedMessage, markInReview: markInReview)
        try await commitModeration(batch)
    }

    /// Warn user: simple counter on the user document, saved together with the
    /// "Warned user" note on the report. Then the user gets an in-app notification.
    func warnUser(uid: String, reportId: String, reason: String? = nil, markInReview: Bool) async throws {
        try moderationRequireNotSelf(uid)
        try requirePermission(.moderateContent)
        let batch = moderationDB.batch()
        batch.updateData([
            "warningCount": FieldValue.increment(Int64(1)),
            "lastWarnedAt": FieldValue.serverTimestamp()
        ], forDocument: moderationDB.collection("users").document(uid))
        addReportAction(to: batch, reportId: reportId, action: ReportAction.warned, markInReview: markInReview)
        try await commitModeration(batch)
        Task { await sendWarningNotification(to: uid, reason: reason) }   // doesn't hold up "Warning recorded"
    }

    /// Tells the warned user through their in-app notifications (Notifications screen and bell badge).
    /// Same fields as ChatService's notifications. Best-effort: if it fails (for example the
    /// Firestore rules don't allow it), the warning above is still saved.
    private func sendWarningNotification(to uid: String, reason: String?) async {
        let reasonText = reason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let body = reasonText.isEmpty
            ? "An admin reviewed a report about your activity. Please follow the StudyVerse community guidelines."
            : "An admin reviewed a report about your activity (reason: \(reasonText)). Please follow the StudyVerse community guidelines."
        do {
            try await moderationDB.collection("users").document(uid)
                .collection("notifications").document()
                .setData([
                    "kind": "warning",
                    "title": "You received a warning",
                    "body": body,
                    "createdAt": Timestamp(date: .now),
                    "isRead": false
                ])
        } catch {
            print("Admin warning notification not sent:", error.localizedDescription)
        }
    }

    /// Deactivate user: writes the raw string "suspended" (AccountStatus.suspended),
    /// saved together with the "Deactivated user" note on the report.
    func suspendUser(uid: String, reportId: String, markInReview: Bool) async throws {
        try moderationRequireNotSelf(uid)
        try requirePermission(.moderateContent)
        try await requireSettingsForAdminAccount(uid, newRole: nil)   // deactivating an admin
        let batch = moderationDB.batch()
        batch.updateData(["status": "suspended"],
                         forDocument: moderationDB.collection("users").document(uid))
        addReportAction(to: batch, reportId: reportId, action: ReportAction.deactivated, markInReview: markInReview)
        try await commitModeration(batch)
    }

    /// Investigate: the report moves to "In Review". Escalate also raises the severity to High
    /// and saves escalated = true, so a report that was High from the start isn't shown as escalated.
    func markReportInReview(id: String, escalate: Bool) async throws {
        try requirePermission(.moderateContent)
        var fields: [String: Any] = [
            "status": "inReview",
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if escalate {
            fields["severity"] = "high"
            fields["escalated"] = true
        }
        do {
            try await moderationDB.collection("reports").document(id).updateData(fields)
        } catch {
            throw moderationError(error)
        }
    }

    /// Reopen: a closed report goes back to "In Review" and the closing details are removed.
    /// Actions already taken stay on the report.
    func reopenReport(id: String) async throws {
        try requirePermission(.moderateContent)
        do {
            try await moderationDB.collection("reports").document(id).updateData([
                "status": "inReview",
                "resolution": FieldValue.delete(),
                "resolvedBy": FieldValue.delete(),
                "resolvedByName": FieldValue.delete(),
                "resolvedAt": FieldValue.delete(),
                "updatedAt": FieldValue.serverTimestamp()
            ])
        } catch {
            throw moderationError(error)
        }
    }

    /// Records a moderation step on the report (for example "Warned user") without closing it,
    /// in the same batch as the action itself.
    /// A New report also moves to "In Review", because an admin is now working on it.
    private func addReportAction(to batch: WriteBatch, reportId: String, action: String, markInReview: Bool) {
        var fields: [String: Any] = [
            "actionsTaken": FieldValue.arrayUnion([action]),
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if markInReview { fields["status"] = "inReview" }
        batch.updateData(fields, forDocument: moderationDB.collection("reports").document(reportId))
    }

    private func commitModeration(_ batch: WriteBatch) async throws {
        do {
            try await batch.commit()
        } catch {
            throw moderationError(error)
        }
    }

    /// Closes the report. `resolution` is "dismissed" or "actioned".
    func resolveReport(id: String, resolution: String, note: String, actionsTaken: [String]) async throws {
        try requirePermission(.moderateContent)
        guard let me = Auth.auth().currentUser else { throw AdminServiceError.notLoggedIn }
        var fields: [String: Any] = [
            "status": "closed",
            "resolution": resolution,
            "resolvedBy": me.uid,
            "resolvedByName": me.displayName ?? me.email ?? "Admin",
            "resolvedAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if !note.isEmpty { fields["adminNote"] = note }
        if !actionsTaken.isEmpty { fields["actionsTaken"] = actionsTaken }
        do {
            try await moderationDB.collection("reports").document(id).updateData(fields)
        } catch {
            throw moderationError(error)
        }
    }

    // MARK: - Helpers

    private func moderationRequireNotSelf(_ uid: String) throws {
        guard let me = Auth.auth().currentUser?.uid else { throw AdminServiceError.notLoggedIn }
        if me == uid { throw AdminServiceError.cannotChangeOwnAccount }
    }

    private func moderationError(_ error: Error) -> AdminServiceError {
        let nsError = error as NSError
        guard nsError.domain == FirestoreErrorDomain else { return .unknown }
        if nsError.code == FirestoreErrorCode.unavailable.rawValue { return .network }
        if nsError.code == FirestoreErrorCode.permissionDenied.rawValue { return .permissionDenied }
        return .unknown
    }
}
