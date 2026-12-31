import Observation
import SwiftUI

// Every tab and route is wrapped in AdminPermissionGate: an admin without the needed
// permission sees "You don't have access" instead of the screen (see AdminModel.swift).

enum AdminRoute: Hashable {
    case userManagement
    case filterUsers
    case tutorApproval
    case support
    case reportedContent
    case performance
    case activity
    case settings
    case adminPermissions
    case appPreferences

    /// The permission needed to open this screen (nil = every admin).
    var requiredPermission: AdminPermission? {
        switch self {
        case .userManagement, .filterUsers: .manageUsers
        case .tutorApproval: .approveTutors
        case .support: .manageTickets
        case .reportedContent: .moderateContent
        case .performance, .activity: .viewAnalytics
        case .settings, .appPreferences: nil
        case .adminPermissions: .manageSettings
        }
    }

    /// Screen title, used by the "no access" screen.
    var title: String {
        switch self {
        case .userManagement: "User Management"
        case .filterUsers: "Filter Users"
        case .tutorApproval: "Tutor Approval"
        case .support: "Support Tickets"
        case .reportedContent: "Reported Content"
        case .performance: "Performance"
        case .activity: "User Activity"
        case .settings: "Settings"
        case .adminPermissions: "Admin Permissions"
        case .appPreferences: "App Preferences"
        }
    }
}

extension View {
    func adminRouteDestinations() -> some View {
        navigationDestination(for: AdminRoute.self) { route in
            AdminPermissionGate(permission: route.requiredPermission, title: route.title) {
                switch route {
                case .userManagement: UserManagementView()
                case .tutorApproval: TutorApprovalView()
                case .support: SupportTicketsView()
                case .filterUsers: UserFilteringView()
                case .reportedContent: ReportedContentView()
                case .performance: PerformanceAnalyticsView()
                case .activity: ActivityTrackingView()
                case .settings: AdminSettingsView()
                case .adminPermissions: AdminPermissionsView()
                case .appPreferences: SettingsView()        // the app's Settings screen (Maira), reused as it is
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

    /// The permission needed for this tab (nil = every admin).
    var requiredPermission: AdminPermission? {
        switch self {
        case .home, .more: nil
        case .users: .manageUsers
        case .support: .manageTickets
        case .reports: .moderateContent
        }
    }
}

// which tab is open (the back arrow uses it to go back to Home)
@MainActor
@Observable
final class AdminNavigator {
    var selectedTab: AdminTab = .home

    /// AdminTabView's sign out, so pushed screens (Settings) use the same one as More.
    @ObservationIgnored var signOut: () -> Void = {}

    func select(_ tab: AdminTab) {
        selectedTab = tab
    }
}

// MARK: - Admin app root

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
                reportsBadge: store.can(.moderateContent) ? store.newReportCount : 0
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
        .onAppear {
            navigator.signOut = signOut
            store.startListening()
        }
        .onDisappear { store.stopListening() }
        // loading / saving problems from the store show as a toast
        .onChange(of: store.errorMessage) { _, message in
            guard let message else { return }
            overlays.toast(message)
            store.errorMessage = nil
        }
        // success messages from the store appear only after the save worked
        .onChange(of: store.successMessage) { _, message in
            guard let message else { return }
            overlays.toast(message)
            store.successMessage = nil
        }
    }

    // stops the live listeners first (they would fail once signed out), then signs out
    private func signOut() {
        store.stopListening()
        do {
            try AuthenticationService.shared.logOut()
            AdminService.shared.currentAdmin = nil
            onLoggedOut()
        } catch {
            store.startListening()
            overlays.toast((error as? LocalizedError)?.errorDescription ?? "Couldn't log out. Please try again.")
        }
    }

    private func root(for tab: AdminTab) -> some View {
        AdminPermissionGate(permission: tab.requiredPermission, title: tab.rawValue, showsBack: false) {
            switch tab {
            case .home: AdminHomeView()
            case .users: UserManagementView()
            case .support: SupportTicketsView()
            case .reports: ReportedContentView()
            case .more: AdminMoreView(onSignOut: signOut)
            }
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

    var onSignOut: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                AdminScreenHeader(title: "More")

                AdminNavSection("Insights", items: [
                    AdminNavItem(title: "Performance", route: .performance),
                    AdminNavItem(title: "User activity", route: .activity),
                ])

                AdminNavSection("Administration", items: [
                    AdminNavItem(title: "Tutor approval",
                                 badge: "\(store.pendingTutorCount) pending",
                                 route: .tutorApproval),
                    AdminNavItem(title: "Filter users by role", route: .filterUsers),
                    AdminNavItem(title: "Settings", route: .settings),
                ])

                AdminSection("Account") {
                    AdminSignOutButton(onSignOut: onSignOut)
                }
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Sign out button (More and Settings)

struct AdminSignOutButton: View {
    let onSignOut: () -> Void
    @Environment(AdminOverlayCenter.self) private var overlays

    var body: some View {
        Button {
            overlays.confirm(
                title: "Log out?",
                message: "You will need to log in again to use the admin tools.",
                actionTitle: "Log out"
            ) {
                onSignOut()
            }
        } label: {
            // Outlined button, like Log out on the student and tutor Profile,
            // so it reads as a button and not as text on the card.
            Label("Log out", systemImage: "rectangle.portrait.and.arrow.right")
                .font(AdminFont.status)
                .foregroundStyle(AdminTheme.primary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(AdminTheme.white.opacity(0.6),
                            in: RoundedRectangle(cornerRadius: AdminTheme.smallCardRadius + 4, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: AdminTheme.smallCardRadius + 4, style: .continuous)
                        .strokeBorder(AdminTheme.primary, lineWidth: 1.5)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(AdminPressableStyle())
        .padding(.vertical, 6)
    }
}

/// Dims a little while pressed, so custom-drawn buttons still feel like buttons.
private struct AdminPressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Permissions: gate, "no access" screen and permission-aware link lists

// Shows `content` when the admin has `permission` (or when none is needed),
// a spinner while the admin's account is still loading, otherwise "no access".
struct AdminPermissionGate<Content: View>: View {
    let permission: AdminPermission?
    let title: String
    var showsBack = true
    @ViewBuilder let content: () -> Content

    @Environment(AdminStore.self) private var store

    var body: some View {
        if let permission {
            if store.can(permission) {
                content()
            } else if store.isCheckingAccess {
                ProgressView()
                    .tint(AdminTheme.indigo)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .adminBackground()
                    .toolbar(.hidden, for: .navigationBar)
            } else {
                AdminNoAccessView(title: title, permission: permission, showsBack: showsBack)
            }
        } else {
            content()
        }
    }
}

struct AdminNoAccessView: View {
    let title: String
    let permission: AdminPermission
    var showsBack = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                AdminScreenHeader(title: title, showsBack: showsBack)
                AdminEmptyState(
                    title: "You don't have access",
                    message: "This needs the \(permission.displayName) permission. Ask an admin with Manage Settings to turn it on.",
                    systemImage: "lock"
                )
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct AdminNavItem: Identifiable {
    let title: String
    var badge: String? = nil
    let route: AdminRoute

    var id: AdminRoute { route }
}

// AdminSection with only the links this admin can open (dividers between them);
// the whole section is hidden when none are left.
struct AdminNavSection: View {
    let title: String
    let items: [AdminNavItem]

    @Environment(AdminStore.self) private var store

    init(_ title: String, items: [AdminNavItem]) {
        self.title = title
        self.items = items
    }

    var body: some View {
        let visible = items.filter { item in
            item.route.requiredPermission.map { store.can($0) } ?? true
        }
        if !visible.isEmpty {
            AdminSection(title) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { AdminDivider() }
                    AdminNavRow(title: item.title, badge: item.badge, route: item.route)
                }
            }
        }
    }
}
