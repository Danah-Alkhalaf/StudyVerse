//  Every Firestore read and write for the admin screens lives here (same
//  style as ChatService / ChannelService: a @MainActor singleton, snapshot
//  listeners that hand plain arrays to the caller, async/throws writes).
//
//  What the admin reads (all live, all admin-only in firestore.rules):
//    users/{uid}                 -> ManagedUser list + tutor applications
//    tutorVerifications/{uid}    -> the details/proof of a tutor application
//                                   (DocumentPreviewView also reads one document on demand)
//    reports/{id}                -> TWO kinds of documents share this collection:
//        - Maira's ReportService  (has "category")  -> support tickets
//        - Malak's ChatService    (has "type")      -> reported content
//    channels/{id}               -> enrollment counts (AdminService+Users.swift)
//    chats/{id}/messages         -> recent messages of a reported chat (AdminService+Reports.swift)
//
//  FIELD MAPPING (Firestore -> admin model)
//
//  ManagedUser (users/{uid})
//    id                = document id (the uid)
//    name              = fullName (falls back to username / email)
//    email             = email
//    role              = role            "student" | "tutor" | "admin"
//    status            = status          active / approved             -> Active
//                                         pending / rejected / suspended -> Inactive
//                      Admin writes: Active -> "active" ("approved" for tutors),
//                      Inactive (Deactivate) -> "suspended". Editing a user only writes
//                      status when the admin changed the status chip, so pending /
//                      rejected tutors keep their application state.
//    registeredAt      = createdAt
//    lastActiveAt      = lastActiveAt (written by ActivityTracker on log in / app active) else createdAt
//    enrolledCourses   = count of channels/{id}.memberIds (students) / channels/{id}.tutorId (tutors)
//    (moderation)      = users.warningCount (+1 per warning) and users.lastWarnedAt, written by
//                        AdminService+Reports.warnUser; not shown in the list yet
//
//  TutorApplication (users/{uid} where role == "tutor" + tutorVerifications/{uid})
//    id                = uid
//    status            = users.status  pending -> Pending, approved/active -> Approved,
//                                      rejected -> Rejected,
//                                      suspended -> NOT listed (a deactivated account is managed
//                                      in User Management; reactivating it there approves it)
//    subjects          = tutorVerifications.courses
//    qualification     = "department · institution"
//    yearsExperience   = 0 (the verification form has no such field)
//    appliedAt         = tutorVerifications.submittedAt (else users.createdAt)
//    documents         = the proof file (tutorVerifications.proofFileName / proofMimeType,
//                        size from proofBase64)
//    infoRequested     = users.infoRequested   (written by admin)
//    adminNote         = users.adminNote       (written by admin)
//    decidedAt         = users.decidedAt       (written by admin)
//
//  SupportTicket (reports/{id} with "category")
//    id                = document id
//    number            = 1001 + position when sorted by createdAt (stable, not stored)
//    title / message   = category title (or otherText) / description
//    requesterName     = users/{uid}.fullName  (uid = report.uid)
//    category          = short category name
//    priority          = priority (NEW optional field), else a default per category
//    status            = status "open" | "pending" | "resolved"
//    submittedAt       = createdAt
//    assignee          = assignee (NEW field)
//    notes / replies   = notes / replies (NEW string arrays)
//
//  ContentReport (reports/{id} with "type")
//    title             = "User report" / "Group report"
//    quote             = details (else reason)
//    reporterName      = users/{reporterId}.fullName
//    reportedUserName  = reportedName
//    reason            = reason
//    severity          = severity (optional), else Medium
//    status            = status "open" -> New, "inReview" -> In Review, "closed" -> Closed
//    Moderation (ReportedContentView) writes status "inReview" / "closed", escalated,
//    resolution ("dismissed" | "actioned"), adminNote, resolvedBy, resolvedByName,
//    resolvedAt, actionsTaken, updatedAt; it can also delete chats/{chatId}/messages/{id}
//    and set users/{uid}.status = "suspended". See AdminService+Reports.swift.
//
//  Creating users: AdminService+Users.createUser makes the Firebase Auth account with
//  the Auth REST API (no second FirebaseApp), so the admin stays signed in, writes
//  users/{uid} + usernames/{username} + users/{uid}/progress/summary as the new user
//  (same as sign up), then sets the chosen role / status with the admin's session and
//  sends a password reset email.
//
//  Admin permissions: users/{uid}.adminPermissions (see AdminModel.swift). Every write
//  below checks the matching permission first (AdminService+Permissions.swift):
//    Manage Users     -> role, status, profile, creating users
//                        (changing an ADMIN account, or making someone an admin, also
//                        needs Manage Settings)
//    Approve Tutors   -> tutor approval
//    Manage Tickets   -> support tickets
//    Moderate Content -> reported content
//    Manage Settings  -> other admins' permissions
//  These checks only stop the app; the Firestore rules must enforce the same thing.

import Foundation
import FirebaseAuth
import FirebaseFirestore

// MARK: - Errors

enum AdminServiceError: LocalizedError {
    case notLoggedIn
    case cannotChangeOwnAccount
    case permissionDenied
    case missingPermission
    case cannotRemoveOwnSettingsAccess
    case network
    case unknown

    var errorDescription: String? {
        switch self {
        case .notLoggedIn:            return "You are not logged in. Please log in again."
        case .cannotChangeOwnAccount: return "You can't change your own role or status."
        case .permissionDenied:       return "Only admins can do this."
        case .missingPermission:      return "You don't have permission to do this."
        case .cannotRemoveOwnSettingsAccess:
            return "You can't remove your own Manage Settings permission."
        case .network:                return "No internet connection. Check your connection and try again."
        case .unknown:                return "Something went wrong. Please try again."
        }
    }
}

// MARK: - Raw documents
// Read by hand (dictionary) instead of Codable, so one odd or half-filled
// document never hides the others from the admin.

struct AdminUserDoc: Identifiable {
    let id: String
    var fullName: String
    var username: String
    var email: String
    var role: UserRole
    var status: AccountStatus
    var createdAt: Date?
    var lastActiveAt: Date?
    var enrolledCourses: Int
    var infoRequested: Bool
    var adminNote: String?
    var decidedAt: Date?
    /// Admins only: the saved permissions, or nil when the field is missing (= all permissions).
    var adminPermissions: Set<AdminPermission>?

    init(id: String, data: [String: Any]) {
        self.id = id
        fullName = data["fullName"] as? String ?? ""
        username = data["username"] as? String ?? ""
        email = data["email"] as? String ?? ""
        role = UserRole(rawValue: data["role"] as? String ?? "") ?? .student
        status = AccountStatus(rawValue: data["status"] as? String ?? "") ?? .active
        createdAt = (data["createdAt"] as? Timestamp)?.dateValue()
        lastActiveAt = (data["lastActiveAt"] as? Timestamp)?.dateValue()
        enrolledCourses = data["enrolledCourses"] as? Int ?? 0
        infoRequested = data["infoRequested"] as? Bool ?? false
        adminNote = data["adminNote"] as? String
        decidedAt = (data["decidedAt"] as? Timestamp)?.dateValue()
        adminPermissions = AdminModel.permissions(fromField: data["adminPermissions"])
    }

    var displayName: String {
        if !fullName.isEmpty { return fullName }
        if !username.isEmpty { return username }
        return email.isEmpty ? "Unknown user" : email
    }
}

struct AdminVerificationDoc: Identifiable {
    let id: String                  // = uid
    var institution: String
    var department: String
    var courses: [String]
    var proofFileName: String
    var proofMimeType: String
    var proofBytes: Int
    var submittedAt: Date?

    init(id: String, data: [String: Any]) {
        self.id = id
        institution = data["institution"] as? String ?? ""
        department = data["department"] as? String ?? ""
        courses = data["courses"] as? [String] ?? []
        proofFileName = data["proofFileName"] as? String ?? ""
        proofMimeType = data["proofMimeType"] as? String ?? ""
        // base64 text is about 4/3 the size of the file
        let base64Length = (data["proofBase64"] as? String)?.count ?? 0
        proofBytes = base64Length * 3 / 4
        submittedAt = (data["submittedAt"] as? Timestamp)?.dateValue()
    }
}

struct AdminReportDoc: Identifiable {
    let id: String
    let data: [String: Any]

    var createdAt: Date? { (data["createdAt"] as? Timestamp)?.dateValue() }
    /// Support tickets come from ReportService (they have "category").
    var isSupportTicket: Bool { data["category"] != nil }
    /// Reported content comes from ChatService (it has "type").
    var isContentReport: Bool { data["type"] != nil && data["category"] == nil }
}

// MARK: - Role helpers

extension ManagedUser.Role {
    init(_ role: UserRole) {
        switch role {
        case .student: self = .student
        case .tutor:   self = .tutor
        case .admin:   self = .admin
        }
    }

    var userRole: UserRole {
        switch self {
        case .student: return .student
        case .tutor:   return .tutor
        case .admin:   return .admin
        }
    }
}

// MARK: - Service

@MainActor
final class AdminService {
    static let shared = AdminService()

    private let db = Firestore.firestore()
    private init() {}

    /// The logged-in admin with their permissions. AdminStore sets it from the users listener;
    /// nil until that has loaded (then every permission check fails).
    var currentAdmin: AdminModel?

    private var users: CollectionReference { db.collection("users") }
    private var verifications: CollectionReference { db.collection("tutorVerifications") }
    private var reports: CollectionReference { db.collection("reports") }

    // MARK: - Live listeners (the caller removes them with ListenerRegistration.remove())

    func listenToUsers(onChange: @escaping ([AdminUserDoc]) -> Void,
                       onError: @escaping (Error) -> Void) -> ListenerRegistration {
        users.addSnapshotListener { snapshot, error in
            Task { @MainActor in
                if let error {
                    print("Admin users listener error:", error.localizedDescription)
                    onError(error)
                    return
                }
                onChange(snapshot?.documents.map { AdminUserDoc(id: $0.documentID, data: $0.data()) } ?? [])
            }
        }
    }

    func listenToVerifications(onChange: @escaping ([AdminVerificationDoc]) -> Void,
                               onError: @escaping (Error) -> Void) -> ListenerRegistration {
        verifications.addSnapshotListener { snapshot, error in
            Task { @MainActor in
                if let error {
                    print("Admin verifications listener error:", error.localizedDescription)
                    onError(error)
                    return
                }
                onChange(snapshot?.documents.map { AdminVerificationDoc(id: $0.documentID, data: $0.data()) } ?? [])
            }
        }
    }

    func listenToReports(onChange: @escaping ([AdminReportDoc]) -> Void,
                         onError: @escaping (Error) -> Void) -> ListenerRegistration {
        reports.addSnapshotListener { snapshot, error in
            Task { @MainActor in
                if let error {
                    print("Admin reports listener error:", error.localizedDescription)
                    onError(error)
                    return
                }
                onChange(snapshot?.documents.map { AdminReportDoc(id: $0.documentID, data: $0.data()) } ?? [])
            }
        }
    }

    // MARK: - Users: role and status

    func setRole(_ role: UserRole, forUser uid: String) async throws {
        try requireNotSelf(uid)
        try requirePermission(.manageUsers)
        try await requireSettingsForAdminAccount(uid, newRole: role)
        try await update(users.document(uid), ["role": role.rawValue])
    }

    /// Active -> "active" (students/admins) or "approved" (tutors).
    /// Inactive -> "suspended": the login check (canLogIn) then keeps them out.
    func setAccountStatus(_ status: AccountStatus, forUser uid: String) async throws {
        try requireNotSelf(uid)
        try requirePermission(.manageUsers)
        try await requireSettingsForAdminAccount(uid, newRole: nil)
        try await update(users.document(uid), ["status": status.rawValue])
    }

    /// "Edit profile" sheet. The email is NOT written: the real login email lives in
    /// Firebase Auth, and AuthenticationService.syncEmailIfChanged would undo the edit.
    /// `status` is nil when the admin didn't touch the status chip, so the stored value
    /// (for example a pending or rejected tutor) is kept as it is.
    func updateProfile(uid: String, fullName: String, role: UserRole, status: AccountStatus?) async throws {
        try requirePermission(.manageUsers)
        var fields: [String: Any] = ["fullName": fullName]
        if uid != Auth.auth().currentUser?.uid {           // never change your own role / status
            try await requireSettingsForAdminAccount(uid, newRole: role)
            fields["role"] = role.rawValue
            if let status { fields["status"] = status.rawValue }
        }
        try await update(users.document(uid), fields)
    }

    // MARK: - Tutor approval

    func approveTutor(uid: String) async throws {
        try requirePermission(.approveTutors)
        try await update(users.document(uid), [
            "role": UserRole.tutor.rawValue,
            "status": AccountStatus.approved.rawValue,
            "infoRequested": false,
            "decidedAt": FieldValue.serverTimestamp()
        ])
    }

    func rejectTutor(uid: String, reason: String?) async throws {
        try requirePermission(.approveTutors)
        var fields: [String: Any] = [
            "status": AccountStatus.rejected.rawValue,
            "infoRequested": false,
            "decidedAt": FieldValue.serverTimestamp()
        ]
        if let reason, !reason.isEmpty { fields["adminNote"] = reason }
        try await update(users.document(uid), fields)
    }

    func requestMoreInfo(uid: String, message: String) async throws {
        try requirePermission(.approveTutors)
        try await update(users.document(uid), [
            "infoRequested": true,
            "adminNote": message
        ])
    }

    /// Undo: back to "pending" so the application shows in the Pending tab again.
    func reopenTutor(uid: String) async throws {
        try requirePermission(.approveTutors)
        try await update(users.document(uid), [
            "status": AccountStatus.pending.rawValue,
            "decidedAt": FieldValue.delete()
        ])
    }

    // MARK: - Support tickets (reports/{id})

    func setTicketStatus(_ status: SupportTicket.Status, ticketId: String) async throws {
        try requirePermission(.manageTickets)
        try await update(reports.document(ticketId), [
            "status": Self.firestoreValue(status),
            "updatedAt": FieldValue.serverTimestamp()
        ])
    }

    func assignTicket(_ ticketId: String, to adminName: String) async throws {
        try requirePermission(.manageTickets)
        try await update(reports.document(ticketId), [
            "assignee": adminName,
            "updatedAt": FieldValue.serverTimestamp()
        ])
    }

    func addNote(_ note: String, toTicket ticketId: String) async throws {
        try requirePermission(.manageTickets)
        try await update(reports.document(ticketId), [
            "notes": FieldValue.arrayUnion([note]),
            "updatedAt": FieldValue.serverTimestamp()
        ])
    }

    /// Saves the reply on the ticket, then sends it to the user's Notifications.
    /// `markPending` also moves an open ticket to "pending" in the same write.
    func reply(_ message: String, toTicket ticketId: String, markPending: Bool) async throws {
        try requirePermission(.manageTickets)
        var fields: [String: Any] = [
            "replies": FieldValue.arrayUnion([message]),
            "updatedAt": FieldValue.serverTimestamp()
        ]
        if markPending { fields["status"] = Self.firestoreValue(.pending) }
        try await update(reports.document(ticketId), fields)

        // Tell the user, so the reply shows in their Notifications (best effort, like warnings).
        if let ticket = try? await reports.document(ticketId).getDocument(),
           let uid = ticket.data()?["uid"] as? String, !uid.isEmpty {
            do {
                try await Firestore.firestore().collection("users").document(uid)
                    .collection("notifications").document()
                    .setData([
                        "kind": "support",
                        "title": "Reply from StudyVerse support",
                        "body": message,
                        "createdAt": Timestamp(date: .now),
                        "isRead": false
                    ])
            } catch {
                print("Support reply notification not sent:", error.localizedDescription)
            }
        }
    }

    // MARK: - Write helpers

    private func requireNotSelf(_ uid: String) throws {
        guard let me = Auth.auth().currentUser?.uid else { throw AdminServiceError.notLoggedIn }
        if me == uid { throw AdminServiceError.cannotChangeOwnAccount }
    }

    private func update(_ ref: DocumentReference, _ fields: [String: Any]) async throws {
        do {
            try await ref.updateData(fields)
        } catch {
            throw Self.friendly(error)
        }
    }

    private static func friendly(_ error: Error) -> AdminServiceError {
        let nsError = error as NSError
        guard nsError.domain == FirestoreErrorDomain else { return .unknown }
        if nsError.code == FirestoreErrorCode.unavailable.rawValue { return .network }
        if nsError.code == FirestoreErrorCode.permissionDenied.rawValue { return .permissionDenied }
        return .unknown
    }

    private static func firestoreValue(_ status: SupportTicket.Status) -> String {
        switch status {
        case .open:     return "open"
        case .pending:  return "pending"
        case .resolved: return "resolved"
        }
    }

    // MARK: - Mapping: Firestore documents -> admin models

    static func managedUsers(from docs: [AdminUserDoc]) -> [ManagedUser] {
        docs.map { doc in
            let registered = doc.createdAt ?? Date()
            return ManagedUser(
                id: doc.id,
                name: doc.displayName,
                email: doc.email,
                role: ManagedUser.Role(doc.role),
                status: doc.status.canLogIn ? .active : .inactive,
                registeredAt: registered,
                lastActiveAt: doc.lastActiveAt ?? registered,
                enrolledCourses: doc.enrolledCourses
            )
        }
    }

    static func applications(users: [AdminUserDoc], verifications: [AdminVerificationDoc]) -> [TutorApplication] {
        let byUID = Dictionary(verifications.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return users.compactMap { user -> TutorApplication? in
            guard user.role == .tutor else { return nil }
            // A deactivated (suspended) account is not an application decision: it is
            // managed in User Management, so it is left out of the approval tabs.
            guard user.status != .suspended else { return nil }
            let verification = byUID[user.id]
            // Skip tutors an admin made directly (no application and nothing to decide).
            guard verification != nil || user.status == .pending || user.status == .rejected else { return nil }

            var documents: [ApplicationDocument] = []
            if let verification, !verification.proofFileName.isEmpty {
                documents.append(ApplicationDocument(fileName: verification.proofFileName,
                                                     sizeMB: Double(verification.proofBytes) / 1_000_000,
                                                     mimeType: verification.proofMimeType))
            }
            let qualification = [verification?.department, verification?.institution]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " · ")

            var application = TutorApplication(
                id: user.id,
                name: user.displayName,
                email: user.email,
                subjects: verification?.courses ?? [],
                qualification: qualification.isEmpty ? "Not provided" : qualification,
                yearsExperience: 0,
                appliedAt: verification?.submittedAt ?? user.createdAt ?? Date(),
                documents: documents
            )
            switch user.status {
            case .pending:           application.status = .pending
            case .approved, .active: application.status = .approved
            case .rejected:          application.status = .rejected
            case .suspended:         return nil          // filtered out above, kept for exhaustiveness
            }
            application.infoRequested = user.infoRequested
            application.adminNote = user.adminNote
            application.decidedAt = user.decidedAt
            return application
        }
    }

    static func tickets(from reports: [AdminReportDoc], users: [AdminUserDoc]) -> [SupportTicket] {
        let byUID = Dictionary(users.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let sorted = reports
            .filter { $0.isSupportTicket }
            .sorted { ($0.createdAt ?? .distantFuture) < ($1.createdAt ?? .distantFuture) }

        return sorted.enumerated().map { index, report in
            let data = report.data
            let categoryRaw = data["category"] as? String ?? "other"
            let category = ReportCategory(rawValue: categoryRaw) ?? .other
            let otherText = (data["otherText"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let title = (category == .other && !otherText.isEmpty) ? otherText : category.title
            let requester = (data["uid"] as? String).flatMap { byUID[$0] }

            var ticket = SupportTicket(
                id: report.id,
                number: 1001 + index,
                title: title,
                message: data["description"] as? String ?? "",
                requesterName: requester?.displayName ?? "Unknown user",
                requesterRole: ManagedUser.Role(requester?.role ?? .student),
                category: categoryName(category),
                priority: priority(from: data["priority"], default: defaultPriority(for: category)),
                status: ticketStatus(from: data["status"] as? String),
                submittedAt: report.createdAt ?? Date()
            )
            ticket.assignee = data["assignee"] as? String
            ticket.notes = data["notes"] as? [String] ?? []
            ticket.replies = data["replies"] as? [String] ?? []
            return ticket
        }
    }

    static func contentReports(from reports: [AdminReportDoc], users: [AdminUserDoc]) -> [ContentReport] {
        let byUID = Dictionary(users.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return reports
            .filter { $0.isContentReport }
            .map { report in
                let data = report.data
                let isGroup = (data["type"] as? String) == "group"
                let reason = data["reason"] as? String ?? "Other"
                let details = (data["details"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let reporter = (data["reporterId"] as? String).flatMap { byUID[$0] }
                let reported: AdminUserDoc? = isGroup ? nil : (data["reportedId"] as? String).flatMap { byUID[$0] }

                return ContentReport(
                    id: report.id,
                    title: isGroup ? "Group report" : "User report",
                    quote: details.isEmpty ? reason : details,
                    reporterName: reporter?.displayName ?? "Unknown user",
                    reportedUserName: data["reportedName"] as? String ?? "Unknown",
                    reportedUserRole: ManagedUser.Role(reported?.role ?? .student),
                    reason: reason,
                    severity: priority(from: data["severity"], default: .medium),
                    status: contentStatus(from: data["status"] as? String),
                    reportedAt: report.createdAt ?? Date()
                )
            }
    }

    // MARK: Small mapping helpers

    private static func categoryName(_ category: ReportCategory) -> String {
        switch category {
        case .bug:           return "Bug"
        case .account:       return "Account"
        case .quiz:          return "Quizzes"
        case .chat:          return "Chat"
        case .inappropriate: return "Inappropriate content"
        case .other:         return "Other"
        }
    }

    private static func defaultPriority(for category: ReportCategory) -> AdminPriority {
        switch category {
        case .inappropriate:   return .high
        case .bug, .account:   return .medium
        case .quiz, .chat, .other: return .low
        }
    }

    private static func priority(from value: Any?, default fallback: AdminPriority) -> AdminPriority {
        guard let text = value as? String else { return fallback }
        return AdminPriority(rawValue: text.capitalized) ?? fallback
    }

    private static func ticketStatus(from value: String?) -> SupportTicket.Status {
        switch value?.lowercased() {
        case "pending":                   return .pending
        case "resolved", "closed":        return .resolved
        default:                          return .open
        }
    }

    private static func contentStatus(from value: String?) -> ContentReport.Status {
        switch value?.lowercased() {
        case "inreview", "in_review", "in review": return .inReview
        case "closed", "resolved":                 return .closed
        default:                                   return .new
        }
    }
}
