import SwiftUI

// Admin Settings (More > Settings).
//   My Account       the logged-in admin from AdminStore.currentAdmin (read-only)
//   Admin Permissions link to AdminPermissionsView, only with Manage Settings
//   App Preferences  link to the app's SettingsView (route .appPreferences)
//   Sign out         the same sign out as More (AdminTabView, through AdminNavigator)

struct AdminSettingsView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminNavigator.self) private var navigator

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                AdminScreenHeader(title: "Settings")

                AdminSection("My Account") {
                    accountRows
                }

                // AdminNavSection hides the section without Manage Settings
                AdminNavSection("Admin Permissions", items: [
                    AdminNavItem(title: "Manage admin permissions", route: .adminPermissions),
                ])

                AdminNavSection("App Preferences", items: [
                    AdminNavItem(title: "Appearance, notifications and sound", route: .appPreferences),
                ])

                AdminSection("Account") {
                    AdminSignOutButton { navigator.signOut() }
                }
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private var accountRows: some View {
        if let admin = store.currentAdmin {
            VStack(alignment: .leading, spacing: 6) {
                AdminLabeledValue("Name", value: admin.fullName)
                AdminLabeledValue("Email", value: admin.email.isEmpty ? "-" : admin.email)
                AdminLabeledValue("Role", value: ManagedUser.Role(admin.role).rawValue)
            }
            .padding(.bottom, 8)

            AdminDivider()

            VStack(alignment: .leading, spacing: 6) {
                Text("My permissions")
                    .font(AdminFont.footnoteSemibold)
                    .foregroundStyle(AdminTheme.text)
                ForEach(AdminPermission.allCases) { permission in
                    AdminLabeledValue(permission.displayName,
                                      value: admin.hasPermission(permission) ? "Allowed" : "Not allowed")
                }
            }
            .padding(.vertical, 8)
        } else if store.isCheckingAccess {
            ProgressView()
                .tint(AdminTheme.indigo)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        } else {
            Text("Your admin account couldn't be loaded.")
                .font(AdminFont.footnote)
                .foregroundStyle(AdminTheme.secondaryText)
                .padding(.vertical, 8)
        }
    }
}
