import Observation
import SwiftUI

// User activity tracking (Figma frame "07 Admin User Activity").
//
// Where "last active" comes from (no new Firestore writes are needed):
//  1. users/{uid}/progress/summary -> streak.lastActiveDate
//     (currently updated when a student completes a study-plan task or practice quiz)
//  2. users/{uid}.lastActiveAt, once Danah adds ActivityTracker (log in / app opened).
//     Until then lastActiveAt is only the registration date, so it is not counted.
// The later of the two is used (ManagedUser.lastActivity in AdminService+Analytics.swift).
// "Active" = at least one recorded activity inside the chosen period.

// MARK: - View model

@MainActor
@Observable
final class ActivityTrackingViewModel {
    enum Period: String, CaseIterable, Hashable {
        case daily = "Daily"
        case weekly = "Weekly"
        case monthly = "Monthly"

        /// Start of the period: today, the last 7 days or the last 30 days.
        var startDate: Date {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: .now)
            switch self {
            case .daily: return today
            case .weekly: return calendar.date(byAdding: .day, value: -6, to: today) ?? today
            case .monthly: return calendar.date(byAdding: .day, value: -29, to: today) ?? today
            }
        }

        var activeLabel: String {
            switch self {
            case .daily: "Active today"
            case .weekly: "Active 7 days"
            case .monthly: "Active 30 days"
            }
        }
    }

    enum RoleFilter: String, CaseIterable, Hashable {
        case all = "All"
        case students = "Students"
        case tutors = "Tutors"

        var role: ManagedUser.Role? {
            switch self {
            case .all: nil
            case .students: .student
            case .tutors: .tutor
            }
        }
    }

    var period: Period = .weekly
    var roleFilter: RoleFilter = .all
    var isShowingInactive = false

    /// Users of the chosen role (admins are left out: they are not learners).
    func users(from all: [ManagedUser]) -> [ManagedUser] {
        all.filter { user in
            guard user.role != .admin else { return false }
            return roleFilter.role.map { user.role == $0 } ?? true
        }
    }

    func isActive(_ user: ManagedUser, progress: [String: AdminUserProgress]) -> Bool {
        guard let last = user.lastActivity(progress: progress[user.id]) else { return false }
        return last >= period.startDate
    }

    /// Bars: how many users were last active on each of the last 7 days
    /// (Daily / Weekly) or in each of the last 5 six-day blocks (Monthly).
    func chartBuckets(users: [ManagedUser], progress: [String: AdminUserProgress]) -> [AdminChartBucket] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let dates = users.compactMap { $0.lastActivity(progress: progress[$0.id]) }

        switch period {
        case .daily, .weekly:
            return (0..<7).reversed().compactMap { daysBack -> AdminChartBucket? in
                guard let start = calendar.date(byAdding: .day, value: -daysBack, to: today),
                      let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
                let count = dates.filter { $0 >= start && (daysBack == 0 || $0 < end) }.count
                return AdminChartBucket(start: start,
                                        label: start.formatted(.dateTime.weekday(.abbreviated)),
                                        count: count)
            }
        case .monthly:
            // 30 days split into 5 blocks of 6 days, oldest first
            return (0..<5).reversed().compactMap { blockBack -> AdminChartBucket? in
                guard let end = calendar.date(byAdding: .day, value: 1 - blockBack * 6, to: today),
                      let start = calendar.date(byAdding: .day, value: -6, to: end) else { return nil }
                let count = dates.filter { $0 >= start && (blockBack == 0 || $0 < end) }.count
                return AdminChartBucket(start: start, label: start.adminShortDate, count: count)
            }
        }
    }

    var chartSubtitle: String {
        switch period {
        case .daily, .weekly: "Users by their last active day"
        case .monthly: "Users by their last active date (6-day blocks)"
        }
    }

    /// Most recently active first; users with no activity at the end.
    func sortedByActivity(_ users: [ManagedUser], progress: [String: AdminUserProgress]) -> [ManagedUser] {
        users.sorted { lhs, rhs in
            let left = lhs.lastActivity(progress: progress[lhs.id])
            let right = rhs.lastActivity(progress: progress[rhs.id])
            switch (left, right) {
            case let (l?, r?): return l > r
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return lhs.name < rhs.name
            }
        }
    }

    func activityCSV(users: [ManagedUser], progress: [String: AdminUserProgress]) -> String {
        let rows = sortedByActivity(users, progress: progress).map { user -> [String] in
            let item = progress[user.id]
            let last = user.lastActivity(progress: item)
            return [
                user.id, user.name, user.email, user.role.rawValue, user.status.rawValue,
                AdminCSV.date(user.registeredAt),
                last.map { AdminCSV.date($0) } ?? "",
                isActive(user, progress: progress) ? "yes" : "no",
                String(item?.currentStreak ?? 0),
                String(item?.quizzesCompleted ?? 0),
                String(item?.totalStudyMinutes ?? 0),
            ]
        }
        return AdminCSV.make(
            header: ["id", "name", "email", "role", "status", "registered_at", "last_active_at",
                     "active_\(period.rawValue.lowercased())", "current_streak", "quizzes_completed", "study_minutes"],
            rows: rows
        )
    }
}

// MARK: - Screen

struct ActivityTrackingView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var viewModel = ActivityTrackingViewModel()
    @State private var loader = AdminProgressLoader()
    @State private var exportURL: URL?

    var body: some View {
        let users = viewModel.users(from: store.users)
        let progress = loader.progress
        let active = users.filter { viewModel.isActive($0, progress: progress) }
        let inactive = users.filter { !viewModel.isActive($0, progress: progress) }

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AdminScreenHeader(title: "User Activity")
                    .padding(.bottom, 1)

                AdminContextTag("Live data · Active = study activity in the period")
                    .padding(.bottom, 12)

                AdminSegmented(ActivityTrackingViewModel.Period.allCases, selection: $viewModel.period) { $0.rawValue }
                    .padding(.bottom, 10)
                AdminSegmented(ActivityTrackingViewModel.RoleFilter.allCases, selection: $viewModel.roleFilter) { $0.rawValue }
                    .padding(.bottom, 12)

                VStack(spacing: 10) {
                    HStack(spacing: 11) {
                        AdminStatCard(value: users.count.formatted(), label: "Registered")
                        AdminStatCard(value: active.count.formatted(), label: viewModel.period.activeLabel)
                        AdminStatCard(value: inactive.count.formatted(), label: "Inactive", tint: .warning)
                    }

                    if loader.isLoading && !loader.hasLoaded {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Loading study activity…")
                                .font(AdminFont.footnote)
                                .foregroundStyle(AdminTheme.secondaryText)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    AdminChartCard(
                        title: "Active users",
                        subtitle: viewModel.chartSubtitle,
                        buckets: viewModel.chartBuckets(users: users, progress: progress),
                        valueName: "users",
                        maxBarHeight: 70
                    )

                    AdminSection("Active vs inactive") {
                        ForEach([ManagedUser.Role.student, .tutor]) { role in
                            let roleUsers = users.filter { $0.role == role }
                            let roleActive = roleUsers.filter { viewModel.isActive($0, progress: progress) }.count
                            if viewModel.roleFilter.role == nil || viewModel.roleFilter.role == role {
                                AdminProgressRow(
                                    title: role.plural,
                                    value: roleUsers.isEmpty ? 0 : Double(roleActive) / Double(roleUsers.count),
                                    detail: "\(roleActive.formatted()) of \(roleUsers.count.formatted())"
                                )
                            }
                        }
                    }

                    AdminSection("Last active") {
                        let recent = viewModel.sortedByActivity(users, progress: progress).prefix(8)
                        if recent.isEmpty {
                            Text("No users yet.")
                                .font(AdminFont.footnote)
                                .foregroundStyle(AdminTheme.secondaryText)
                                .padding(.vertical, 4)
                        }
                        ForEach(Array(recent)) { user in
                            AdminLabeledValue("\(user.name) · \(user.role.rawValue)",
                                              value: lastActiveText(user, progress: progress))
                                .padding(.vertical, 1)
                        }
                    }
                }
            }
            .adminContentWidth()
        }
        .refreshable { await reload() }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AdminActionBar {
                if let exportURL {
                    ShareLink(item: exportURL, preview: SharePreview("StudyVerse user activity")) {
                        Text("Export")
                    }
                    .buttonStyle(.admin)
                    .frame(maxWidth: 100)
                } else {
                    Button("Export") { makeExport(users: users) }
                        .buttonStyle(.admin)
                        .frame(maxWidth: 100)
                }

                Button("View Inactive Users") { viewModel.isShowingInactive = true }
                    .buttonStyle(.adminProminent)
                    .disabled(inactive.isEmpty)
            }
        }
        .navigationDestination(isPresented: $viewModel.isShowingInactive) {
            AdminUserListView(
                title: "Inactive Users",
                users: viewModel.sortedByActivity(inactive, progress: progress)
            ) { user in
                lastActiveText(user, progress: progress)
            }
            .adminAboveNavbar()
        }
        .task { await reload() }
        .task(id: "\(viewModel.period.rawValue)-\(viewModel.roleFilter.rawValue)-\(store.users.count)-\(loader.hasLoaded)") {
            makeExport(users: users)
        }
        .onChange(of: loader.errorMessage) { _, message in
            if let message { overlays.toast(message) }
        }
    }

    private func lastActiveText(_ user: ManagedUser, progress: [String: AdminUserProgress]) -> String {
        user.lastActivity(progress: progress[user.id]).map { $0.adminRelative } ?? "No activity yet"
    }

    private func reload() async {
        await loader.load(uids: store.users.map(\.id))
    }

    private func makeExport(users: [ManagedUser]) {
        let csv = viewModel.activityCSV(users: users, progress: loader.progress)
        exportURL = AdminCSVFile.write(csv, name: "StudyVerse-activity-\(viewModel.period.rawValue.lowercased())-\(AdminCSVFile.today)")
    }
}
