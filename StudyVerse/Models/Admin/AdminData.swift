import Foundation
import FirebaseFirestore
import Observation

// All the admin data in one place: the models, the sample data and the store.
// The live data comes from Firestore through AdminService (AdminStore below).
// The sample data is only kept for SwiftUI previews (see AdminStore.preview).

// MARK: - Users

// a StudyVerse account as the admin sees it
struct ManagedUser: Identifiable, Hashable, Sendable {
    enum Role: String, CaseIterable, Identifiable, Hashable, Sendable {
        case student = "Student"
        case tutor = "Tutor"
        case admin = "Admin"

        var id: String { rawValue }

        var plural: String {
            switch self {
            case .student: "Students"
            case .tutor: "Tutors"
            case .admin: "Admins"
            }
        }
    }

    enum Status: String, CaseIterable, Hashable, Sendable {
        case active = "Active"
        case inactive = "Inactive"
    }

    let id: String
    var name: String
    var email: String
    var role: Role
    var status: Status
    var registeredAt: Date
    var lastActiveAt: Date
    var enrolledCourses: Int

    init(
        id: String = UUID().uuidString,
        name: String,
        email: String,
        role: Role,
        status: Status = .active,
        registeredAt: Date,
        lastActiveAt: Date,
        enrolledCourses: Int = 0
    ) {
        self.id = id
        self.name = name
        self.email = email
        self.role = role
        self.status = status
        self.registeredAt = registeredAt
        self.lastActiveAt = lastActiveAt
        self.enrolledCourses = enrolledCourses
    }
}

// MARK: - Tutor applications

struct ApplicationDocument: Identifiable, Hashable, Sendable {
    let id = UUID()
    let fileName: String
    let sizeMB: Double
    var mimeType: String = ""

    init(fileName: String, sizeMB: Double, mimeType: String = "") {
        self.fileName = fileName
        self.sizeMB = sizeMB
        self.mimeType = mimeType
    }

    // "PDF", "JPG", "PNG"... from the file extension, else from the MIME type, else "File"
    var kindText: String {
        let ext = (fileName as NSString).pathExtension
        if !ext.isEmpty { return ext.uppercased() }
        let mime = mimeType.lowercased()
        if mime.contains("pdf") { return "PDF" }
        if let subtype = mime.split(separator: "/").last, mime.contains("/"), !subtype.isEmpty {
            return subtype.uppercased()
        }
        return "File"
    }

    var sizeText: String { "\(kindText) · \(sizeMB.formatted(.number.precision(.fractionLength(1)))) MB" }
}

struct TutorApplication: Identifiable, Hashable, Sendable {
    enum Status: String, CaseIterable, Hashable, Sendable {
        case pending = "Pending"
        case approved = "Approved"
        case rejected = "Rejected"
    }

    let id: String
    var name: String
    var email: String
    var subjects: [String]
    var qualification: String
    var yearsExperience: Int
    var appliedAt: Date
    var documents: [ApplicationDocument]
    var status: Status = .pending
    var infoRequested = false
    var adminNote: String?
    var decidedAt: Date?

    init(
        id: String = UUID().uuidString,
        name: String,
        email: String,
        subjects: [String],
        qualification: String,
        yearsExperience: Int,
        appliedAt: Date,
        documents: [ApplicationDocument]
    ) {
        self.id = id
        self.name = name
        self.email = email
        self.subjects = subjects
        self.qualification = qualification
        self.yearsExperience = yearsExperience
        self.appliedAt = appliedAt
        self.documents = documents
    }
}

// MARK: - Priority (used by tickets and reports)

enum AdminPriority: String, CaseIterable, Identifiable, Hashable, Sendable {
    case high = "High"
    case medium = "Medium"
    case low = "Low"

    var id: String { rawValue }
}

// MARK: - Support tickets

struct SupportTicket: Identifiable, Hashable, Sendable {
    enum Status: String, CaseIterable, Hashable, Sendable {
        case open = "Open"
        case pending = "Pending"
        case resolved = "Resolved"
    }

    let id: String
    var number: Int
    var title: String
    var message: String
    var requesterName: String
    var requesterRole: ManagedUser.Role
    var category: String
    var priority: AdminPriority
    var status: Status
    var submittedAt: Date
    var assignee: String?
    var notes: [String] = []
    var replies: [String] = []

    var code: String { "#SP-\(number)" }

    init(
        id: String = UUID().uuidString,
        number: Int,
        title: String,
        message: String,
        requesterName: String,
        requesterRole: ManagedUser.Role,
        category: String,
        priority: AdminPriority,
        status: Status,
        submittedAt: Date
    ) {
        self.id = id
        self.number = number
        self.title = title
        self.message = message
        self.requesterName = requesterName
        self.requesterRole = requesterRole
        self.category = category
        self.priority = priority
        self.status = status
        self.submittedAt = submittedAt
    }
}

// MARK: - Reported content (only used for the "new reports" count on Home and the navbar)

struct ContentReport: Identifiable, Hashable, Sendable {
    enum Status: String, CaseIterable, Hashable, Sendable {
        case new = "New"
        case inReview = "In Review"
        case closed = "Closed"
    }

    let id: String
    var title: String
    var quote: String
    var reporterName: String
    var reportedUserName: String
    var reportedUserRole: ManagedUser.Role
    var reason: String
    var severity: AdminPriority
    var status: Status
    var reportedAt: Date

    init(
        id: String = UUID().uuidString,
        title: String,
        quote: String,
        reporterName: String,
        reportedUserName: String,
        reportedUserRole: ManagedUser.Role,
        reason: String,
        severity: AdminPriority,
        status: Status,
        reportedAt: Date
    ) {
        self.id = id
        self.title = title
        self.quote = quote
        self.reporterName = reporterName
        self.reportedUserName = reportedUserName
        self.reportedUserRole = reportedUserRole
        self.reason = reason
        self.severity = severity
        self.status = status
        self.reportedAt = reportedAt
    }
}

// MARK: - Sample data

// test data for SwiftUI previews only (the app itself loads real data from Firebase)
enum AdminSampleData {
    static var users: [ManagedUser] {
        [
            ManagedUser(name: "Maya Khalil", email: "maya.k@example.com", role: .student,
                        registeredAt: .adminDaysAgo(74), lastActiveAt: .adminDaysAgo(0, hours: 1), enrolledCourses: 3),
            ManagedUser(name: "Omar Hassan", email: "omar.h@example.com", role: .tutor,
                        registeredAt: .adminDaysAgo(46), lastActiveAt: .adminDaysAgo(1), enrolledCourses: 4),
            ManagedUser(name: "Layla Ahmed", email: "layla.a@example.com", role: .admin,
                        registeredAt: .adminDaysAgo(300), lastActiveAt: .adminDaysAgo(0, hours: 2)),
            ManagedUser(name: "Yusuf Ali", email: "yusuf.a@example.com", role: .student,
                        registeredAt: .adminDaysAgo(20), lastActiveAt: .adminDaysAgo(2), enrolledCourses: 2),
            ManagedUser(name: "Sara Nasser", email: "sara.n@example.com", role: .tutor,
                        registeredAt: .adminDaysAgo(55), lastActiveAt: .adminDaysAgo(0, hours: 5), enrolledCourses: 2),
            ManagedUser(name: "Noor Hassan", email: "noor.h@example.com", role: .student,
                        registeredAt: .adminDaysAgo(12), lastActiveAt: .adminDaysAgo(0, hours: 3), enrolledCourses: 4),
            ManagedUser(name: "Omar Ali", email: "omar.ali@example.com", role: .student,
                        registeredAt: .adminDaysAgo(33), lastActiveAt: .adminDaysAgo(3), enrolledCourses: 1),
            ManagedUser(name: "Fatima Saleh", email: "fatima.s@example.com", role: .student, status: .inactive,
                        registeredAt: .adminDaysAgo(150), lastActiveAt: .adminDaysAgo(41), enrolledCourses: 1),
            ManagedUser(name: "Ahmed Jaber", email: "ahmed.j@example.com", role: .tutor, status: .inactive,
                        registeredAt: .adminDaysAgo(210), lastActiveAt: .adminDaysAgo(64), enrolledCourses: 0),
            ManagedUser(name: "Zainab Isa", email: "zainab.i@example.com", role: .student,
                        registeredAt: .adminDaysAgo(8), lastActiveAt: .adminDaysAgo(0, hours: 6), enrolledCourses: 2),
            ManagedUser(name: "Hassan Mahdi", email: "hassan.m@example.com", role: .admin,
                        registeredAt: .adminDaysAgo(260), lastActiveAt: .adminDaysAgo(4)),
            ManagedUser(name: "Mariam Yousif", email: "mariam.y@example.com", role: .student,
                        registeredAt: .adminDaysAgo(95), lastActiveAt: .adminDaysAgo(12), enrolledCourses: 3),
            ManagedUser(name: "Ali Redha", email: "ali.r@example.com", role: .tutor,
                        registeredAt: .adminDaysAgo(120), lastActiveAt: .adminDaysAgo(9), enrolledCourses: 3),
            ManagedUser(name: "Huda Qasim", email: "huda.q@example.com", role: .student, status: .inactive,
                        registeredAt: .adminDaysAgo(180), lastActiveAt: .adminDaysAgo(88), enrolledCourses: 0),
        ]
    }

    static var applications: [TutorApplication] {
        [
            TutorApplication(
                name: "Sara Nasser", email: "sara.n@example.com",
                subjects: ["Databases", "SQL", "Data Modeling"],
                qualification: "MSc Computer Science", yearsExperience: 6, appliedAt: .adminDaysAgo(1),
                documents: [ApplicationDocument(fileName: "CV_Sara_Nasser.pdf", sizeMB: 1.2),
                            ApplicationDocument(fileName: "Degree_Certificate.pdf", sizeMB: 0.8)]
            ),
            TutorApplication(
                name: "Khaled Mansour", email: "khaled.m@example.com",
                subjects: ["Algorithms", "Python"],
                qualification: "BSc Software Engineering", yearsExperience: 3, appliedAt: .adminDaysAgo(2),
                documents: [ApplicationDocument(fileName: "CV_Khaled_Mansour.pdf", sizeMB: 0.9)]
            ),
            TutorApplication(
                name: "Hiba Farouk", email: "hiba.f@example.com",
                subjects: ["Web Development", "JavaScript"],
                qualification: "BSc Information Technology", yearsExperience: 4, appliedAt: .adminDaysAgo(3),
                documents: [ApplicationDocument(fileName: "CV_Hiba_Farouk.pdf", sizeMB: 1.1),
                            ApplicationDocument(fileName: "Teaching_Certificate.pdf", sizeMB: 0.6)]
            ),
            TutorApplication(
                name: "Rana Aziz", email: "rana.a@example.com",
                subjects: ["Mobile Programming", "Swift"],
                qualification: "MSc Mobile Computing", yearsExperience: 5, appliedAt: .adminDaysAgo(4),
                documents: [ApplicationDocument(fileName: "CV_Rana_Aziz.pdf", sizeMB: 1.4)]
            ),
            TutorApplication(
                name: "Jassim Nabeel", email: "jassim.n@example.com",
                subjects: ["Networking", "Security"],
                qualification: "BSc Computer Engineering", yearsExperience: 2, appliedAt: .adminDaysAgo(5),
                documents: [ApplicationDocument(fileName: "CV_Jassim_Nabeel.pdf", sizeMB: 0.7)]
            ),
            TutorApplication(
                name: "Dana Kareem", email: "dana.k@example.com",
                subjects: ["Statistics", "R"],
                qualification: "MSc Data Science", yearsExperience: 7, appliedAt: .adminDaysAgo(6),
                documents: [ApplicationDocument(fileName: "CV_Dana_Kareem.pdf", sizeMB: 1.0)]
            ),
            TutorApplication(
                name: "Ebrahim Saeed", email: "ebrahim.s@example.com",
                subjects: ["UI/UX Design", "Figma"],
                qualification: "BA Graphic Design", yearsExperience: 3, appliedAt: .adminDaysAgo(7),
                documents: [ApplicationDocument(fileName: "Portfolio_Ebrahim.pdf", sizeMB: 3.2)]
            ),
        ]
    }

    static var tickets: [SupportTicket] {
        [
            SupportTicket(number: 1042, title: "Can't join Section A", message: "My join code says it has expired.",
                          requesterName: "Maya Khalil", requesterRole: .student, category: "Account access",
                          priority: .high, status: .open, submittedAt: .adminDaysAgo(0, hours: 3)),
            SupportTicket(number: 1039, title: "Quiz results not showing", message: "Students can't see their quiz scores after submitting.",
                          requesterName: "Omar Hassan", requesterRole: .tutor, category: "Quizzes",
                          priority: .medium, status: .pending, submittedAt: .adminDaysAgo(1)),
            SupportTicket(number: 1036, title: "Request to change email", message: "I'd like to use my university email instead.",
                          requesterName: "Yusuf Ali", requesterRole: .student, category: "Account settings",
                          priority: .low, status: .open, submittedAt: .adminDaysAgo(2)),
            SupportTicket(number: 1033, title: "Cannot upload PDF", message: "Upload fails at 90% for a 15 MB lecture file.",
                          requesterName: "Sara Nasser", requesterRole: .tutor, category: "Materials",
                          priority: .medium, status: .open, submittedAt: .adminDaysAgo(3)),
            SupportTicket(number: 1028, title: "Flashcards out of order", message: "Generated flashcards appear in a random order.",
                          requesterName: "Noor Hassan", requesterRole: .student, category: "AI resources",
                          priority: .low, status: .resolved, submittedAt: .adminDaysAgo(6)),
        ]
    }

    static var reports: [ContentReport] {
        [
            ContentReport(title: "Comment in Section A forum", quote: "This answer is useless. You should quit.",
                          reporterName: "Noor Hassan", reportedUserName: "Omar Ali", reportedUserRole: .student,
                          reason: "Harassment", severity: .high, status: .new, reportedAt: .adminDaysAgo(0, hours: 2)),
            ContentReport(title: "Spam link in Chat", quote: "Get free exam answers at cheap-answers.example",
                          reporterName: "Layla Ahmed", reportedUserName: "Mariam Yousif", reportedUserRole: .student,
                          reason: "Spam", severity: .medium, status: .inReview, reportedAt: .adminDaysAgo(0, hours: 5)),
            ContentReport(title: "Inappropriate profile photo", quote: "Profile picture flagged by a group member.",
                          reporterName: "Sara Nasser", reportedUserName: "Huda Qasim", reportedUserRole: .student,
                          reason: "Inappropriate image", severity: .low, status: .new, reportedAt: .adminDaysAgo(1)),
            ContentReport(title: "Copied quiz in shared folder", quote: "Quiz copied word-for-word from a paid textbook.",
                          reporterName: "Omar Hassan", reportedUserName: "Zainab Isa", reportedUserRole: .student,
                          reason: "Copyright", severity: .medium, status: .new, reportedAt: .adminDaysAgo(2)),
            ContentReport(title: "Off-topic posts in group", quote: "Repeated advertising in Databases revision group.",
                          reporterName: "Ali Redha", reportedUserName: "Yusuf Ali", reportedUserRole: .student,
                          reason: "Spam", severity: .low, status: .closed, reportedAt: .adminDaysAgo(5)),
        ]
    }
}

// MARK: - Sample totals shown in the designs

// The big numbers from the Figma designs (like "1,248 users" and "38 tickets").
// No longer shown in the app (the screens use the real counts); kept for previews.
// Each total = Figma number - sample records at the start + sample records now,
// so the numbers still change when the admin does something
// (for example resolving a ticket changes "14 open" to "13 open").
enum AdminSampleTotals {
    // numbers from the Figma frames
    static let users = 1_248
    static let activeThisWeek = 742
    static let tickets = 38
    static let openTickets = 14
    static let newReports = 12
    static let reportsBadge = 5

    // updates a Figma total based on how the sample records changed
    static func adjusted(_ designTotal: Int, initialRecords: Int, currentRecords: Int) -> Int {
        max(designTotal - initialRecords + currentRecords, currentRecords)
    }

    // how many sample records there are at the start
    // (worked out from the lists so the maths stays right if the lists change)
    static let initialUsers = AdminSampleData.users.count
    static let initialActiveThisWeek = AdminSampleData.users.filter { $0.lastActiveAt > .adminDaysAgo(7) }.count
    static let initialTickets = AdminSampleData.tickets.count
    static let initialOpenTickets = AdminSampleData.tickets.filter { $0.status == .open }.count
    static let initialNewReports = AdminSampleData.reports.filter { $0.status == .new }.count
}


// MARK: - Admin store

// All admin screens read from this one store, so when the admin does something
// on one screen (like approving a tutor) the dashboard numbers update straight away.
//
// The data is live from Firestore (through AdminService): startListening() attaches
// the listeners when the admin side appears and stopListening() removes them.
// Writes go to Firestore and the listeners bring the change back, so the arrays
// below are only ever filled by the listeners (Firestore also fires the listener
// straight away for the admin's own writes, so the screens still feel instant).
//
// Permissions: the logged-in admin (currentAdmin) and the admin list (adminAccounts) are
// built from the same users listener, so they update live when another admin changes
// them. can(_:) is what the screens check; previews can do everything.
//
// AdminStore.preview is a store filled with sample data for SwiftUI previews.
@MainActor
@Observable
final class AdminStore {
    var adminName: String
    private(set) var users: [ManagedUser] = []
    private(set) var applications: [TutorApplication] = []
    private(set) var tickets: [SupportTicket] = []
    private(set) var reports: [ContentReport] = []

    /// The logged-in admin with their permissions (nil until the users listener has loaded,
    /// or if this account isn't an admin).
    private(set) var currentAdmin: AdminModel?
    /// Every admin account, for the Admin Permissions screen.
    private(set) var adminAccounts: [AdminModel] = []
    /// True once the users listener answered (or failed), so the screens stop showing a spinner.
    private(set) var hasCheckedAccess = false
    /// True once the reports listener answered (Reported Content shows a spinner until then).
    private(set) var hasLoadedReports = false
    /// Goes up every time the lists are rebuilt, so screens that read the raw documents
    /// (Reported Content) know when to rebuild too.
    private(set) var dataRevision = 0

    /// The last problem (loading or saving). AdminTabView shows it as a toast and clears it.
    var errorMessage: String?
    /// Set only after a save succeeded. AdminTabView shows it as a toast and clears it.
    var successMessage: String?

    // raw Firestore documents, kept so the lists above can be rebuilt when any one changes
    // (Reported Content reads userDocs and reportDocs instead of listening again)
    @ObservationIgnored private(set) var userDocs: [AdminUserDoc] = []
    @ObservationIgnored private var verificationDocs: [AdminVerificationDoc] = []
    @ObservationIgnored private(set) var reportDocs: [AdminReportDoc] = []
    @ObservationIgnored private var listeners: [ListenerRegistration] = []
    @ObservationIgnored private var enrollmentCounts: [String: Int] = [:]   // uid -> channels joined / taught
    @ObservationIgnored private let isPreview: Bool

    init(adminName: String = "Admin") {
        self.adminName = adminName
        self.isPreview = false
    }

    // sample data, for SwiftUI previews only (no Firebase is touched)
    private init(previewName: String,
                 users: [ManagedUser],
                 applications: [TutorApplication],
                 tickets: [SupportTicket],
                 reports: [ContentReport]) {
        self.adminName = previewName
        self.isPreview = true
        self.users = users
        self.applications = applications
        self.tickets = tickets
        self.reports = reports
    }

    static var preview: AdminStore {
        AdminStore(previewName: "Layla Ahmed",
                   users: AdminSampleData.users,
                   applications: AdminSampleData.applications,
                   tickets: AdminSampleData.tickets,
                   reports: AdminSampleData.reports)
    }

    // MARK: - Live data

    /// Call when the admin screens appear.
    func startListening() {
        guard !isPreview, listeners.isEmpty else { return }
        let service = AdminService.shared
        let onError: (Error) -> Void = { [weak self] _ in
            self?.errorMessage = "Couldn't load the latest admin data. Check your connection and admin access."
        }

        listeners.append(service.listenToUsers(onChange: { [weak self] docs in
            self?.userDocs = docs
            self?.hasCheckedAccess = true
            self?.rebuild()
        }, onError: { [weak self] error in
            self?.hasCheckedAccess = true
            onError(error)
        }))

        listeners.append(service.listenToVerifications(onChange: { [weak self] docs in
            self?.verificationDocs = docs
            self?.rebuild()
        }, onError: onError))

        listeners.append(service.listenToReports(onChange: { [weak self] docs in
            self?.reportDocs = docs
            self?.hasLoadedReports = true
            self?.rebuild()
        }, onError: onError))

        listeners.append(service.listenToEnrollmentCounts(onChange: { [weak self] counts in
            self?.enrollmentCounts = counts
            self?.rebuild()
        }, onError: { _ in }))      // counts just stay 0 if the admin can't read channels
    }

    /// Call when the admin screens disappear (and before signing out).
    func stopListening() {
        listeners.forEach { $0.remove() }
        listeners.removeAll()
    }

    // turns the raw documents into the models the screens use
    private func rebuild() {
        users = AdminService.applyingEnrollment(AdminService.managedUsers(from: userDocs), counts: enrollmentCounts)
        applications = AdminService.applications(users: userDocs, verifications: verificationDocs)
        tickets = AdminService.tickets(from: reportDocs, users: userDocs)
        reports = AdminService.contentReports(from: reportDocs, users: userDocs)

        let uid = AdminService.shared.currentUID
        adminAccounts = userDocs.compactMap { AdminModel(doc: $0) }
            .sorted { $0.fullName.localizedCaseInsensitiveCompare($1.fullName) == .orderedAscending }
        currentAdmin = adminAccounts.first { $0.id != nil && $0.id == uid }
        AdminService.shared.currentAdmin = currentAdmin
        dataRevision += 1
    }

    // MARK: - Permissions

    /// True when the logged-in admin has `permission` (always true in previews).
    func can(_ permission: AdminPermission) -> Bool {
        isPreview || (currentAdmin?.hasPermission(permission) ?? false)
    }

    /// True while the screens should wait (live store, users not loaded yet).
    var isCheckingAccess: Bool { !isPreview && !hasCheckedAccess }

    // runs a Firestore write; success shows `success` (if any), a failure becomes errorMessage
    private func perform(success: String? = nil, _ work: @escaping @MainActor () async throws -> Void) {
        guard !isPreview else { return }
        Task {
            do {
                try await work()
                if let success { successMessage = success }
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again."
            }
        }
    }

    // MARK: - Dashboard counts

    var firstName: String {
        adminName.split(separator: " ").first.map(String.init) ?? adminName
    }

    var activeThisWeekCount: Int {
        users.filter { $0.lastActiveAt > .adminDaysAgo(7) }.count
    }

    var openTicketCount: Int {
        tickets.filter { $0.status == .open }.count
    }

    var newReportCount: Int {
        reports.filter { $0.status == .new }.count
    }

    var pendingTutorCount: Int {
        applications.filter { $0.status == .pending }.count
    }

    var adminNames: [String] {
        users.filter { $0.role == .admin }.map(\.name)
    }

    // MARK: - Users

    func user(withID id: ManagedUser.ID?) -> ManagedUser? {
        guard let id else { return nil }
        return users.first { $0.id == id }
    }

    // saves the name, role and status (the email is not saved: it is the login email, owned by Firebase Auth)
    // The status is only written when the admin changed it: an "Inactive" pending or rejected
    // tutor would otherwise be rewritten to "suspended" just by saving their name.
    func updateUser(_ user: ManagedUser, success: String? = nil) {
        let original = self.user(withID: user.id)
        let newStatus: AccountStatus? = original?.status == user.status
            ? nil
            : Self.accountStatus(for: user.status, role: user.role)
        perform(success: success) {
            try await AdminService.shared.updateProfile(uid: user.id,
                                                        fullName: user.name,
                                                        role: user.role.userRole,
                                                        status: newStatus)
        }
    }

    func setStatus(_ status: ManagedUser.Status, forUser id: ManagedUser.ID, success: String? = nil) {
        guard let user = user(withID: id) else { return }
        let newStatus = Self.accountStatus(for: status, role: user.role)
        perform(success: success) {
            try await AdminService.shared.setAccountStatus(newStatus, forUser: id)
        }
    }

    func setRole(_ role: ManagedUser.Role, forUser id: ManagedUser.ID, success: String? = nil) {
        perform(success: success) {
            try await AdminService.shared.setRole(role.userRole, forUser: id)
        }
    }

    // sends the normal Firebase password reset email to the user
    func sendPasswordReset(to user: ManagedUser, success: String? = nil) {
        let email = user.email
        perform(success: success) {
            try await AuthenticationService.shared.sendPasswordReset(to: email)
        }
    }

    // Active -> active (tutors: approved). Inactive -> suspended, which the login check blocks.
    private static func accountStatus(for status: ManagedUser.Status, role: ManagedUser.Role) -> AccountStatus {
        switch status {
        case .active:   return role == .tutor ? .approved : .active
        case .inactive: return .suspended
        }
    }

    // MARK: - Tutor approval workflow

    // approves the application and gives the person an approved tutor account
    func approveApplication(_ id: TutorApplication.ID, success: String? = nil) {
        perform(success: success) { try await AdminService.shared.approveTutor(uid: id) }
    }

    func rejectApplication(_ id: TutorApplication.ID, reason: String?, success: String? = nil) {
        perform(success: success) { try await AdminService.shared.rejectTutor(uid: id, reason: reason) }
    }

    func requestMoreInfo(_ id: TutorApplication.ID, message: String, success: String? = nil) {
        perform(success: success) { try await AdminService.shared.requestMoreInfo(uid: id, message: message) }
    }

    // puts an approved or rejected application back to pending (undo)
    func reopenApplication(_ id: TutorApplication.ID, success: String? = nil) {
        perform(success: success) { try await AdminService.shared.reopenTutor(uid: id) }
    }

    // MARK: - Ticket status management

    func setTicketStatus(_ status: SupportTicket.Status, ticket id: SupportTicket.ID, success: String? = nil) {
        perform(success: success) { try await AdminService.shared.setTicketStatus(status, ticketId: id) }
    }

    func assignTicket(_ id: SupportTicket.ID, to adminName: String, success: String? = nil) {
        perform(success: success) { try await AdminService.shared.assignTicket(id, to: adminName) }
    }

    func addNote(_ note: String, toTicket id: SupportTicket.ID, success: String? = nil) {
        perform(success: success) { try await AdminService.shared.addNote(note, toTicket: id) }
    }

    // sends a reply; an open ticket becomes "Pending" while we wait for the user
    func reply(_ message: String, toTicket id: SupportTicket.ID, success: String? = nil) {
        let shouldMarkPending = tickets.first(where: { $0.id == id })?.status == .open
        perform(success: success) { try await AdminService.shared.reply(message, toTicket: id, markPending: shouldMarkPending) }
    }
}
