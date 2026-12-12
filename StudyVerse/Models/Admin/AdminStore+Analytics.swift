import Foundation

// Analytics numbers and CSV export for the admin Performance screen
// (Figma frame "Admin Performance").
// Everything here is worked out from the live data AdminStore already loaded
// (users, tickets, tutor applications, content reports), so it adds no Firestore listeners.
// Learning totals are loaded by AdminProgressLoader, which reads every user's progress summary
// through AdminService.fetchProgressSummaries (both in AdminService+Analytics.swift).

// MARK: - Time range (Figma: 7 days / 30 days / 90 days / Year)

enum AdminAnalyticsRange: String, CaseIterable, Identifiable, Hashable, Sendable {
    case sevenDays
    case thirtyDays
    case ninetyDays
    case year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sevenDays: "7 days"
        case .thirtyDays: "30 days"
        case .ninetyDays: "90 days"
        case .year: "Year"
        }
    }

    var days: Int {
        switch self {
        case .sevenDays: 7
        case .thirtyDays: 30
        case .ninetyDays: 90
        case .year: 365
        }
    }

    // the range is the last `days` days, up to now
    var startDate: Date {
        Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .now
    }

    // the same length of time just before the range (for the "+12%" change)
    var previousStartDate: Date {
        Calendar.current.date(byAdding: .day, value: -days, to: startDate) ?? startDate
    }

    // how the growth chart is split: days for a week, weeks for 30 / 90 days, months for a year
    var bucketComponent: Calendar.Component {
        switch self {
        case .sevenDays: .day
        case .thirtyDays, .ninetyDays: .weekOfYear
        case .year: .month
        }
    }

    var bucketCount: Int {
        switch self {
        case .sevenDays: 7
        case .thirtyDays: 5
        case .ninetyDays: 13
        case .year: 12
        }
    }

    var bucketDescription: String {
        switch self {
        case .sevenDays: "New registrations per day"
        case .thirtyDays, .ninetyDays: "New registrations per week"
        case .year: "New registrations per month"
        }
    }
}

// MARK: - Chart data

struct AdminChartBucket: Identifiable, Hashable, Sendable {
    let start: Date
    let label: String
    let count: Int
    var id: Date { start }
}

struct AdminLabelCount: Identifiable, Hashable, Sendable {
    let label: String
    let count: Int
    var id: String { label }
}

// Totals from every student's progress summary (users/{uid}/progress/summary).
// These are all-time totals: the progress summary keeps running totals, not dates.
struct AdminLearningTotals: Hashable, Sendable {
    var learners = 0            // users that have a progress summary
    var quizzesCompleted = 0
    var perfectScores = 0
    var materialsStudied = 0
    var tasksCompleted = 0
    var totalStudyMinutes = 0

    var averageStudyMinutes: Int {
        learners == 0 ? 0 : totalStudyMinutes / learners
    }

    static let empty = AdminLearningTotals()
}

extension AdminStore {

    // MARK: - Users

    func userCount(_ role: ManagedUser.Role) -> Int {
        users.filter { $0.role == role }.count
    }

    // new accounts per day / week / month inside the selected range, oldest first
    // (empty ones count as 0). The first bucket starts exactly at range.startDate,
    // so registrations from before the range are never counted, even when they
    // fall in the same calendar week or month. The buckets together cover
    // range.startDate up to now, so they add up to signupCount(in:).
    func growth(in range: AdminAnalyticsRange) -> [AdminChartBucket] {
        let calendar = Calendar.current
        let component = range.bucketComponent
        let now = Date.now

        var buckets: [AdminChartBucket] = []
        var lower = range.startDate
        while lower < now, buckets.count < 400 {
            // the bucket ends at the next calendar boundary (next day / week / month)
            guard let upper = calendar.dateInterval(of: component, for: lower)?.end, upper > lower else { break }
            // the last bucket has no upper limit, exactly like signupCount(in:),
            // so a registration time slightly ahead of this device's clock is still counted
            let isLast = upper >= now
            let count = users.filter { $0.registeredAt >= lower && (isLast || $0.registeredAt < upper) }.count
            buckets.append(AdminChartBucket(start: lower,
                                            label: Self.bucketLabel(lower, index: buckets.count, range: range),
                                            count: count))
            lower = upper
        }
        return buckets
    }

    func signupCount(in range: AdminAnalyticsRange) -> Int {
        let start = range.startDate
        return users.filter { $0.registeredAt >= start }.count
    }

    // change in sign-ups compared with the period just before (nil when there is nothing to compare)
    func signupChangePercent(in range: AdminAnalyticsRange) -> Int? {
        let start = range.startDate
        let previousStart = range.previousStartDate
        let current = users.filter { $0.registeredAt >= start }.count
        let previous = users.filter { $0.registeredAt >= previousStart && $0.registeredAt < start }.count
        guard previous > 0 else { return nil }
        return Int((Double(current - previous) / Double(previous) * 100).rounded())
    }

    var roleBreakdown: [AdminLabelCount] {
        ManagedUser.Role.allCases.map { role in
            AdminLabelCount(label: role.plural, count: userCount(role))
        }
    }

    var accountStatusBreakdown: [AdminLabelCount] {
        ManagedUser.Status.allCases.map { status in
            AdminLabelCount(label: status.rawValue, count: users.filter { $0.status == status }.count)
        }
    }

    // MARK: - Support, tutors, reports (inside the range)

    func ticketsByStatus(in range: AdminAnalyticsRange) -> [AdminLabelCount] {
        let start = range.startDate
        let inRange = tickets.filter { $0.submittedAt >= start }
        return SupportTicket.Status.allCases.map { status in
            AdminLabelCount(label: status.rawValue, count: inRange.filter { $0.status == status }.count)
        }
    }

    // biggest first, at most `limit`
    func ticketsByCategory(in range: AdminAnalyticsRange, limit: Int = 6) -> [AdminLabelCount] {
        let start = range.startDate
        var counts: [String: Int] = [:]
        for ticket in tickets where ticket.submittedAt >= start {
            let name = ticket.category.trimmingCharacters(in: .whitespacesAndNewlines)
            counts[name.isEmpty ? "Other" : name, default: 0] += 1
        }
        return counts
            .map { AdminLabelCount(label: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.label < $1.label }
            .prefix(limit)
            .map { $0 }
    }

    func applicationsByStatus(in range: AdminAnalyticsRange) -> [AdminLabelCount] {
        let start = range.startDate
        let inRange = applications.filter { $0.appliedAt >= start }
        return TutorApplication.Status.allCases.map { status in
            AdminLabelCount(label: status.rawValue, count: inRange.filter { $0.status == status }.count)
        }
    }

    func reportsByStatus(in range: AdminAnalyticsRange) -> [AdminLabelCount] {
        let start = range.startDate
        let inRange = reports.filter { $0.reportedAt >= start }
        return ContentReport.Status.allCases.map { status in
            AdminLabelCount(label: status.rawValue, count: inRange.filter { $0.status == status }.count)
        }
    }

    // MARK: - CSV export

    // one report for the chosen range: summary, growth chart, breakdowns and learning totals
    func analyticsReportCSV(range: AdminAnalyticsRange, learning: AdminLearningTotals?) -> String {
        var rows: [[String]] = [
            ["Report", "Range", range.title, ""],
            ["Report", "From", AdminCSV.date(range.startDate), ""],
            ["Report", "To", AdminCSV.date(.now), ""],
            ["Summary", "Total users", String(users.count), ""],
            ["Summary", "Students", String(userCount(.student)), ""],
            ["Summary", "Tutors", String(userCount(.tutor)), ""],
            ["Summary", "Admins", String(userCount(.admin)), ""],
            ["Summary", "New registrations in range", String(signupCount(in: range)), ""],
            ["Summary", "Change vs previous period (%)",
             signupChangePercent(in: range).map { String($0) } ?? "", ""],
        ]
        for bucket in growth(in: range) {
            rows.append(["User growth", bucket.label, String(bucket.count), AdminCSV.date(bucket.start)])
        }
        for item in accountStatusBreakdown {
            rows.append(["Account status", item.label, String(item.count), ""])
        }
        for item in applicationsByStatus(in: range) {
            rows.append(["Tutor applications", item.label, String(item.count), ""])
        }
        for item in ticketsByStatus(in: range) {
            rows.append(["Support tickets", item.label, String(item.count), ""])
        }
        for item in ticketsByCategory(in: range) {
            rows.append(["Ticket categories", item.label, String(item.count), ""])
        }
        for item in reportsByStatus(in: range) {
            rows.append(["Reported content", item.label, String(item.count), ""])
        }
        if let learning {
            rows.append(contentsOf: [
                ["Learning activity (all time)", "Learners", String(learning.learners), ""],
                ["Learning activity (all time)", "Quizzes completed", String(learning.quizzesCompleted), ""],
                ["Learning activity (all time)", "Perfect scores", String(learning.perfectScores), ""],
                ["Learning activity (all time)", "Materials studied", String(learning.materialsStudied), ""],
                ["Learning activity (all time)", "Tasks completed", String(learning.tasksCompleted), ""],
                ["Learning activity (all time)", "Total study minutes", String(learning.totalStudyMinutes), ""],
                ["Learning activity (all time)", "Average study minutes per learner", String(learning.averageStudyMinutes), ""],
            ])
        }
        return AdminCSV.make(header: ["section", "metric", "value", "period_start"], rows: rows)
    }

    // full lists, one CSV each
    var usersCSV: String {
        AdminCSV.make(
            header: ["id", "name", "email", "role", "status", "registered_at", "enrolled_courses"],
            rows: users.map { user in
                [user.id, user.name, user.email, user.role.rawValue, user.status.rawValue,
                 AdminCSV.date(user.registeredAt), String(user.enrolledCourses)]
            }
        )
    }

    var ticketsCSV: String {
        AdminCSV.make(
            header: ["id", "code", "title", "category", "priority", "status", "requester", "requester_role", "submitted_at", "assignee"],
            rows: tickets.map { ticket in
                [ticket.id, ticket.code, ticket.title, ticket.category, ticket.priority.rawValue, ticket.status.rawValue,
                 ticket.requesterName, ticket.requesterRole.rawValue, AdminCSV.date(ticket.submittedAt), ticket.assignee ?? ""]
            }
        )
    }

    var applicationsCSV: String {
        AdminCSV.make(
            header: ["id", "name", "email", "subjects", "qualification", "status", "applied_at", "decided_at"],
            rows: applications.map { application in
                [application.id, application.name, application.email, application.subjects.joined(separator: "; "),
                 application.qualification, application.status.rawValue,
                 AdminCSV.date(application.appliedAt), application.decidedAt.map { AdminCSV.date($0) } ?? ""]
            }
        )
    }

    // MARK: - Helpers

    // labels must be unique: a range can start and end on the same weekday (7 days)
    // or in the same month of two different years (Year), e.g. "Fri 4" and "Fri 11",
    // "Dec 25" and "Dec 26"
    private static func bucketLabel(_ date: Date, index: Int, range: AdminAnalyticsRange) -> String {
        switch range {
        case .sevenDays: date.formatted(.dateTime.weekday(.abbreviated).day())
        case .thirtyDays, .ninetyDays: "W\(index + 1)"
        case .year: date.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
        }
    }
}

// MARK: - CSV helper

enum AdminCSV {
    // a full CSV text: header + rows, CRLF line ends, UTF-8 byte order mark so Excel reads accents correctly
    static func make(header: [String], rows: [[String]]) -> String {
        let lines = ([header] + rows).map { row in
            row.map { escape($0) }.joined(separator: ",")
        }
        return "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
    }

    // quotes a field when needed and doubles inner quotes (RFC 4180);
    // a leading = + - @ gets a ' in front so spreadsheets don't run it as a formula
    // (plain numbers such as -12 are left as they are)
    static func escape(_ value: String) -> String {
        var text = value
        if let first = text.first, "=+-@".contains(first), Double(text) == nil {
            text = "'" + text
        }
        let needsQuotes = text.contains(",") || text.contains("\"") || text.contains("\n") || text.contains("\r")
        if needsQuotes {
            return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return text
    }

    static func date(_ date: Date) -> String {
        date.formatted(.iso8601)
    }
}
