//
//  AdminService+Reports.swift
//  StudyVerse
//
//  Reported-content moderation (reports/{id} documents that have a "type" field).
//
//  Firestore fields the admin WRITES here:
//    reports/{id}.status          "inReview" (Investigate / Escalate) or "closed" (Dismiss,
//                                 or after an action). AdminService.contentStatus maps these
//                                 to In Review / Closed, so the "new reports" count still works.
//    reports/{id}.severity        "high" (Escalate)
//    reports/{id}.resolution      "dismissed" | "actioned"
//    reports/{id}.adminNote       optional text
//    reports/{id}.resolvedBy      admin uid
//    reports/{id}.resolvedByName  admin display name
//    reports/{id}.resolvedAt      server timestamp
//    reports/{id}.actionsTaken    array of strings, e.g. "Deleted message", "Warned user"
//                                 (added one by one with addReportAction)
//    reports/{id}.updatedAt       server timestamp
//    users/{uid}.warningCount     incremented by 1 (Warn user)
//    users/{uid}.lastWarnedAt     server timestamp
//    users/{uid}.status           "suspended" (Deactivate user)
//    chats/{chatId}/messages/{messageId}   deleted (Delete message)
//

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
    func deleteMessage(chatId: String, messageId: String) async throws {
        do {
            try await moderationDB.collection("chats").document(chatId)
                .collection("messages").document(messageId).delete()
        } catch {
            throw moderationError(error)
        }
    }

    /// Warn user: simple counter on the user document.
    func warnUser(uid: String) async throws {
        try moderationRequireNotSelf(uid)
        do {
            try await moderationDB.collection("users").document(uid).updateData([
                "warningCount": FieldValue.increment(Int64(1)),
                "lastWarnedAt": FieldValue.serverTimestamp()
            ])
        } catch {
            throw moderationError(error)
        }
    }

    /// Deactivate user: writes the raw string "suspended" (AccountStatus.suspended).
    func suspendUser(uid: String) async throws {
        try moderationRequireNotSelf(uid)
        do {
            try await moderationDB.collection("users").document(uid).updateData([
                "status": "suspended"
            ])
        } catch {
            throw moderationError(error)
        }
    }

    /// Investigate: the report moves to "In Review". Escalate also raises the severity to High.
    func markReportInReview(id: String, escalate: Bool) async throws {
        var fields: [String: Any] = [
            "status": "inReview",
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if escalate { fields["severity"] = "high" }
        do {
            try await moderationDB.collection("reports").document(id).updateData(fields)
        } catch {
            throw moderationError(error)
        }
    }

    /// Records a moderation step on the report (for example "Warned user") without closing it.
    /// A New report also moves to "In Review", because an admin is now working on it.
    func addReportAction(id: String, action: String, markInReview: Bool) async throws {
        var fields: [String: Any] = [
            "actionsTaken": FieldValue.arrayUnion([action]),
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if markInReview { fields["status"] = "inReview" }
        do {
            try await moderationDB.collection("reports").document(id).updateData(fields)
        } catch {
            throw moderationError(error)
        }
    }

    /// Closes the report. `resolution` is "dismissed" or "actioned".
    func resolveReport(id: String, resolution: String, note: String, actionsTaken: [String]) async throws {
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
