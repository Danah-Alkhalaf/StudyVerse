import Observation
import SwiftUI

// The structure of the admin side: routes, tabs, the custom navbar and the More screen.

// every admin screen that can be opened from Home or More
enum AdminRoute: Hashable {
    case userManagement
    case filterUsers
    case tutorApproval
    case support
    case reportedContent
    case performance
    case activity
    case settings
}

extension View {
    // tells the navigation stack which screen to open for each route
    // screens that are not part of my tasks show "Coming soon" for now
    func adminRouteDestinations() -> some View {
        navigationDestination(for: AdminRoute.self) { route in
            Group {
                switch route {
                case .userManagement: UserManagementView()
                case .tutorApproval: TutorApprovalView()
                case .support: SupportTicketsView()
                case .filterUsers: UserFilteringView()
                case .reportedContent: ReportedContentView()
                case .performance: PerformanceAnalyticsView()
                case .activity: ActivityTrackingView()
                case .settings: AdminComingSoonView(title: "Settings")
                }
            }
            .adminAboveNavbar()
        }
    }

    // Keeps a screen's content and its bottom action bar above the floating navbar.
    // The navbar is drawn on top of the tabs (AdminTabView), so every tab root and every
    // pushed screen gets this space at the bottom of its safe area.
    func adminAboveNavbar() -> some View {
        safeAreaPadding(.bottom, AdminTheme.navbarHeight + 4)
    }
}

// MARK: - Tabs and navigator

enum AdminTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case users = "Users"
    case support = "Support"
    case reports = "Reports"
    case more = "More"

    var id: String { rawValue }

    var icon: AdminIconData {
        switch self {
        case .home: AdminIcons.home
        case .users: AdminIcons.users
        case .support: AdminIcons.support
        case .reports: AdminIcons.reports
        case .more: AdminIcons.more
        }
    }
}

// which tab is open (the back arrow uses it to go back to Home)
@MainActor
@Observable
final class AdminNavigator {
    var selectedTab: AdminTab = .home

    func select(_ tab: AdminTab) {
        selectedTab = tab
    }
}

// MARK: - Admin app root

// The start of the admin side of StudyVerse.
// RootView shows this after a user with role "admin" logs in:
// AdminTabView(adminName: user.fullName, onLoggedOut: { ... })
struct AdminTabView: View {
    @State private var store: AdminStore
    @State private var navigator = AdminNavigator()
    @State private var overlays = AdminOverlayCenter()

    /// Called after the admin signed out (More > Sign out).
    private let onLoggedOut: () -> Void

    init(adminName: String = "Admin", onLoggedOut: @escaping () -> Void = {}) {
        _store = State(initialValue: AdminStore(adminName: adminName))
        self.onLoggedOut = onLoggedOut
    }

    var body: some View {
        ZStack {
            // each tab has its own navigation stack, so it remembers where you were
            ForEach(AdminTab.allCases) { tab in
                NavigationStack {
                    root(for: tab)
                        .adminAboveNavbar()
                        .adminRouteDestinations()
                }
                .opacity(navigator.selectedTab == tab ? 1 : 0)
                .allowsHitTesting(navigator.selectedTab == tab)
                .accessibilityHidden(navigator.selectedTab != tab)
            }
        }
        // drawn on top of the tabs (not as a safe-area inset), so a screen's own bottom
        // action bar sits above it instead of behind it (see adminAboveNavbar)
        .overlay(alignment: .bottom) {
            AdminNavbar(
                selection: navigator.selectedTab,
                reportsBadge: store.newReportCount
            ) { tab in
                navigator.select(tab)
            }
            .padding(.horizontal, AdminTheme.screenPadding)
            .padding(.bottom, 4)
            .background(AdminTheme.white.ignoresSafeArea(edges: .bottom))
        }
        .background(AdminTheme.white.ignoresSafeArea())
        .tint(AdminTheme.indigo)
        // the pop-up host goes before .environment so the pop-ups can use the store too
        .adminOverlayHost(overlays)
        .environment(store)
        .environment(navigator)
        .environment(overlays)
        // live Firestore data: listen while the admin side is on screen
        .onAppear { store.startListening() }
        .onDisappear { store.stopListening() }
        // loading / saving problems from the store show as a toast
        .onChange(of: store.errorMessage) { _, message in
            guard let message else { return }
            overlays.toast(message)
            store.errorMessage = nil
        }
    }

    // stops the live listeners first (they would fail once signed out), then signs out
    private func signOut() {
        store.stopListening()
        do {
            try AuthenticationService.shared.logOut()
            onLoggedOut()
        } catch {
            store.startListening()
            overlays.toast((error as? LocalizedError)?.errorDescription ?? "Couldn't sign out. Please try again.")
        }
    }

    @ViewBuilder
    private func root(for tab: AdminTab) -> some View {
        switch tab {
        case .home: AdminHomeView()
        case .users: UserManagementView()
        case .support: SupportTicketsView()
        case .reports: ReportedContentView()
        case .more: AdminMoreView(onSignOut: signOut)
        }
    }
}

// MARK: - Admin navbar (Figma: 358 x 70, radius 35, white pill on the open tab)

struct AdminNavbar: View {
    let selection: AdminTab
    let reportsBadge: Int
    let onSelect: (AdminTab) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AdminTab.allCases) { tab in
                item(tab)
            }
        }
        .padding(6)
        .frame(height: AdminTheme.navbarHeight)
        .frame(maxWidth: 420)
        .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.navbarRadius, style: .continuous))
        .adminFloatingShadow()
    }

    private func item(_ tab: AdminTab) -> some View {
        let isActive = tab == selection
        return Button {
            onSelect(tab)
        } label: {
            VStack(spacing: 3) {
                AdminIcon(tab.icon)
                    .opacity(isActive ? 1 : 0.7)
                Text(tab.rawValue)
                    .font(isActive ? AdminFont.tabLabelActive : AdminFont.tabLabel)
                    .foregroundStyle(isActive ? AdminTheme.text : AdminTheme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if isActive {
                    RoundedRectangle(cornerRadius: AdminTheme.navItemRadius, style: .continuous)
                        .fill(AdminTheme.white)
                }
            }
            .overlay(alignment: .top) {
                if tab == .reports, reportsBadge > 0 {
                    Text("\(reportsBadge)")
                        .font(AdminFont.tabLabelActive)
                        .foregroundStyle(AdminTheme.onPrimary)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(AdminTheme.indigo, in: Capsule())
                        .offset(x: 14, y: 2)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab == .reports && reportsBadge > 0 ? "\(tab.rawValue), \(reportsBadge) new" : tab.rawValue)
        .accessibilityAddTraits(isActive ? [.isSelected, .isButton] : .isButton)
    }
}

// MARK: - More (Figma frame "09 Admin More")

struct AdminMoreView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminOverlayCenter.self) private var overlays

    /// Signs the admin out (AdminTabView does the work).
    var onSignOut: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                AdminScreenHeader(title: "More")

                AdminSection("Insights") {
                    AdminNavRow(title: "Performance", route: .performance)
                    AdminDivider()
                    AdminNavRow(title: "User activity", route: .activity)
                }

                AdminSection("Administration") {
                    AdminNavRow(
                        title: "Tutor approval",
                        badge: "\(store.pendingTutorCount) pending",
                        route: .tutorApproval
                    )
                    AdminDivider()
                    AdminNavRow(title: "Filter users by role", route: .filterUsers)
                    AdminDivider()
                    AdminNavRow(title: "Settings", route: .settings)
                }

                AdminSection("Account") {
                    Button("Sign out") {
                        overlays.confirm(
                            title: "Sign out?",
                            message: "You will need to log in again to use the admin tools.",
                            actionTitle: "Sign out"
                        ) {
                            onSignOut()
                        }
                    }
                    .buttonStyle(.admin)
                    .padding(.vertical, 6)
                }
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Coming soon (placeholder for screens outside my tasks)

// keeps the Figma buttons and rows working until these screens are added
struct AdminComingSoonView: View {
    let title: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                AdminScreenHeader(title: title)
                AdminEmptyState(
                    title: "Coming soon",
                    message: "This screen will be added in a later update.",
                    systemImage: "hammer"
                )
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
    }
}
