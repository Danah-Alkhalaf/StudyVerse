import SwiftUI

// Platform performance (Figma frame "05 Admin Performance").
//
// Live data:
//  - users, sign-ups, tickets, tutor applications and reports come from AdminStore
//    (the Firestore listeners that are already running for the admin side)
//  - learning activity comes from every user's progress summary
//    (users/{uid}/progress/summary, read once when the screen opens; AdminProgressLoader)
//
// Export Report = a CSV file
// (AdminStore.analyticsReportCSV in AdminStore+Analytics.swift).
struct PerformanceAnalyticsView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var range: AdminAnalyticsRange = .thirtyDays
    @State private var loader = AdminProgressLoader()
    @State private var exportURL: URL?

    var body: some View {
        let learning = loader.learningTotals

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AdminScreenHeader(title: "Performance")
                    .padding(.bottom, 1)

                AdminContextTag("Live data · \(store.users.count.formatted()) users")
                    .padding(.bottom, 12)

                AdminSegmented(AdminAnalyticsRange.allCases, selection: $range) { $0.title }
                    .padding(.bottom, 14)

                VStack(spacing: 12) {
                    HStack(spacing: 11) {
                        AdminStatCard(value: store.users.count.formatted(), label: "Total users")
                        AdminStatCard(value: store.userCount(.student).formatted(), label: "Students")
                        AdminStatCard(value: store.userCount(.tutor).formatted(), label: "Tutors")
                    }

                    growthCard

                    learningSection(learning)

                    engagementSection

                    AdminSection("Moderation & support (\(range.title))") {
                        AdminLabeledValue("New tickets", value: total(store.ticketsByStatus(in: range)).formatted())
                        AdminLabeledValue("Open tickets", value: count(store.ticketsByStatus(in: range), SupportTicket.Status.open.rawValue).formatted())
                        AdminLabeledValue("Tutor applications", value: total(store.applicationsByStatus(in: range)).formatted())
                        AdminLabeledValue("Content reports", value: total(store.reportsByStatus(in: range)).formatted())
                    }
                }
            }
            .adminContentWidth()
        }
        .refreshable { await reload() }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
        .task { await reload() }
        // create a new CSV file when the range, record counts or loading state changes
        .task(id: exportKey) { makeExport() }
        .onChange(of: loader.errorMessage) { _, message in
            if let message { overlays.toast(message) }
        }
    }

    // MARK: - User growth

    private var growthCard: some View {
        let change = store.signupChangePercent(in: range)
        return AdminChartCard(
            title: "User growth",
            subtitle: "\(range.bucketDescription) · \(store.signupCount(in: range).formatted()) new",
            buckets: store.growth(in: range),
            valueName: "new users"
        ) {
            if let change {
                AdminBadge(text: "\(change >= 0 ? "+" : "")\(change)%")
                    .accessibilityLabel("Change versus the previous \(range.title): \(change) percent")
            }
        }
    }

    // MARK: - Learning activity (all time, from progress summaries)

    @ViewBuilder
    private func learningSection(_ learning: AdminLearningTotals?) -> some View {
        AdminSection("Learning activity (all time)") {
            if let learning {
                AdminLabeledValue("Quizzes completed", value: learning.quizzesCompleted.formatted())
                AdminLabeledValue("Perfect scores", value: learning.perfectScores.formatted())
                AdminLabeledValue("Materials studied", value: learning.materialsStudied.formatted())
                AdminLabeledValue("Tasks completed", value: learning.tasksCompleted.formatted())
                AdminLabeledValue("Average study time", value: "\(learning.averageStudyMinutes.formatted()) min per learner")
            } else if loader.isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Loading study activity…")
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                }
                .padding(.vertical, 6)
            } else {
                Text("Study activity couldn't be loaded. Pull down to try again.")
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)
                    .padding(.vertical, 6)
            }
        }
    }

    // MARK: - Engagement (inside the range)

    private var engagementSection: some View {
        let learners = store.users.filter { $0.role == .student }
        let activeInRange = learners.filter { user in
            user.lastActivity(progress: loader.progress[user.id]).map { $0 >= range.startDate } ?? false
        }.count
        let withQuiz = learners.filter { (loader.progress[$0.id]?.quizzesCompleted ?? 0) > 0 }.count
        let accounts = store.accountStatusBreakdown
        let activeAccounts = accounts.first { $0.label == ManagedUser.Status.active.rawValue }?.count ?? 0

        return AdminSection("Engagement") {
            AdminProgressRow(
                title: "Students active in \(range.title.lowercased())",
                value: share(activeInRange, of: learners.count),
                detail: "\(activeInRange) of \(learners.count)"
            )
            AdminProgressRow(
                title: "Students who took a quiz",
                value: share(withQuiz, of: learners.count),
                detail: "\(withQuiz) of \(learners.count)"
            )
            AdminProgressRow(
                title: "Active accounts",
                value: share(activeAccounts, of: store.users.count),
                detail: "\(activeAccounts) of \(store.users.count)"
            )
        }
    }

    // MARK: - Bottom bar: Export Report

    private var actionBar: some View {
        AdminActionBar {
            if let exportURL {
                ShareLink(item: exportURL, preview: SharePreview("StudyVerse performance report (\(range.title))")) {
                    Text("Export Report")
                }
                .buttonStyle(.adminProminent)
            } else {
                Button("Export Report") { makeExport() }
                    .buttonStyle(.adminProminent)
            }
        }
    }

    // MARK: - Helpers

    private func reload() async {
        await loader.load(uids: store.users.map(\.id))
    }

    // rebuilds when the range, record counts or loading state changes
    private var exportKey: String {
        "\(range.rawValue)-\(store.users.count)-\(store.tickets.count)-\(store.reports.count)-\(store.applications.count)-\(loader.hasLoaded)"
    }

    private func makeExport() {
        let csv = store.analyticsReportCSV(range: range, learning: loader.learningTotals)
        exportURL = AdminCSVFile.write(csv, name: "StudyVerse-performance-\(range.rawValue)-\(AdminCSVFile.today)")
        if exportURL == nil { overlays.toast("Couldn't create the report file.") }
    }

    private func share(_ part: Int, of whole: Int) -> Double {
        whole == 0 ? 0 : Double(part) / Double(whole)
    }

    private func total(_ items: [AdminLabelCount]) -> Int {
        items.reduce(0) { $0 + $1.count }
    }

    private func count(_ items: [AdminLabelCount], _ label: String) -> Int {
        items.first { $0.label == label }?.count ?? 0
    }
}
