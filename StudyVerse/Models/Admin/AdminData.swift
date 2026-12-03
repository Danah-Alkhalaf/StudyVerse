import Foundation
import Observation

// All the admin data in one place: the models, the sample data and the store.
// For now everything uses clearly labelled sample data (no Firebase yet).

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

    let id: UUID
    var name: String
    var email: String
    var role: Role
    var status: Status
    var registeredAt: Date
    var lastActiveAt: Date
    var enrolledCourses: Int

    init(
        id: UUID = UUID(),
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

    var sizeText: String { "PDF · \(sizeMB.formatted(.number.precision(.fractionLength(1)))) MB" }
}

struct TutorApplication: Identifiable, Hashable, Sendable {
    enum Status: String, CaseIterable, Hashable, Sendable {
        case pending = "Pending"
        case approved = "Approved"
        case rejected = "Rejected"
    }

    let id: UUID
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
        id: UUID = UUID(),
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

    let id: UUID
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
        id: UUID = UUID(),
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

    let id: UUID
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
        id: UUID = UUID(),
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

// test data for the demo (later this can be loaded from Firebase instead)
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
// They are sample numbers and always show next to a "Sample data" label.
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
// It uses sample data for now. To connect Firebase later, load the arrays in init
// and save the changes inside each method.
@MainActor
@Observable
final class AdminStore {
    var adminName: String
    var users: [ManagedUser]
    var applications: [TutorApplication]
    var tickets: [SupportTicket]
    var reports: [ContentReport]

    init(
        adminName: String = "Layla Ahmed",
        users: [ManagedUser] = AdminSampleData.users,
        applications: [TutorApplication] = AdminSampleData.applications,
        tickets: [SupportTicket] = AdminSampleData.tickets,
        reports: [ContentReport] = AdminSampleData.reports
    ) {
        self.adminName = adminName
        self.users = users
        self.applications = applications
        self.tickets = tickets
        self.reports = reports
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

    func addUser(name: String, email: String, role: ManagedUser.Role) {
        users.append(
            ManagedUser(name: name, email: email, role: role, registeredAt: .now, lastActiveAt: .now)
        )
    }

    func updateUser(_ user: ManagedUser) {
        guard let index = users.firstIndex(where: { $0.id == user.id }) else { return }
        users[index] = user
    }

    func setStatus(_ status: ManagedUser.Status, forUser id: ManagedUser.ID) {
        guard let index = users.firstIndex(where: { $0.id == id }) else { return }
        users[index].status = status
    }

    func setRole(_ role: ManagedUser.Role, forUser id: ManagedUser.ID) {
        guard let index = users.firstIndex(where: { $0.id == id }) else { return }
        users[index].role = role
    }

    // MARK: - Tutor approval workflow

    // approves the application and gives the person an active tutor account
    func approveApplication(_ id: TutorApplication.ID) {
        guard let index = applications.firstIndex(where: { $0.id == id }) else { return }
        applications[index].status = .approved
        applications[index].decidedAt = .now
        applications[index].infoRequested = false

        let application = applications[index]
        if let userIndex = users.firstIndex(where: { $0.email.lowercased() == application.email.lowercased() }) {
            users[userIndex].role = .tutor
            users[userIndex].status = .active
        } else {
            users.append(
                ManagedUser(name: application.name, email: application.email, role: .tutor,
                            registeredAt: .now, lastActiveAt: .now)
            )
        }
    }

    func rejectApplication(_ id: TutorApplication.ID, reason: String?) {
        guard let index = applications.firstIndex(where: { $0.id == id }) else { return }
        applications[index].status = .rejected
        applications[index].decidedAt = .now
        applications[index].adminNote = reason
    }

    func requestMoreInfo(_ id: TutorApplication.ID, message: String) {
        guard let index = applications.firstIndex(where: { $0.id == id }) else { return }
        applications[index].infoRequested = true
        applications[index].adminNote = message
    }

    // puts an approved or rejected application back to pending (undo)
    func reopenApplication(_ id: TutorApplication.ID) {
        guard let index = applications.firstIndex(where: { $0.id == id }) else { return }
        applications[index].status = .pending
        applications[index].decidedAt = nil
    }

    // MARK: - Ticket status management

    func setTicketStatus(_ status: SupportTicket.Status, ticket id: SupportTicket.ID) {
        guard let index = tickets.firstIndex(where: { $0.id == id }) else { return }
        tickets[index].status = status
    }

    func assignTicket(_ id: SupportTicket.ID, to adminName: String) {
        guard let index = tickets.firstIndex(where: { $0.id == id }) else { return }
        tickets[index].assignee = adminName
    }

    func addNote(_ note: String, toTicket id: SupportTicket.ID) {
        guard let index = tickets.firstIndex(where: { $0.id == id }) else { return }
        tickets[index].notes.append(note)
    }

    // sends a reply; an open ticket becomes "Pending" while we wait for the user
    func reply(_ message: String, toTicket id: SupportTicket.ID) {
        guard let index = tickets.firstIndex(where: { $0.id == id }) else { return }
        tickets[index].replies.append(message)
        if tickets[index].status == .open {
            tickets[index].status = .pending
        }
    }
}
