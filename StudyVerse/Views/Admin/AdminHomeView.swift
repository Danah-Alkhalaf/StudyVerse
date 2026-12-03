import SwiftUI
import UIKit

// The admin Home dashboard (Figma frame "01 Admin Home Dashboard").
// The numbers are sample totals that update when the admin does something.
struct AdminHomeView: View {
    @Environment(AdminStore.self) private var store

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    var body: some View {
        let totalUsers = AdminSampleTotals.adjusted(
            AdminSampleTotals.users,
            initialRecords: AdminSampleTotals.initialUsers,
            currentRecords: store.users.count
        )
        let activeThisWeek = AdminSampleTotals.adjusted(
            AdminSampleTotals.activeThisWeek,
            initialRecords: AdminSampleTotals.initialActiveThisWeek,
            currentRecords: store.activeThisWeekCount
        )
        let openTickets = AdminSampleTotals.adjusted(
            AdminSampleTotals.openTickets,
            initialRecords: AdminSampleTotals.initialOpenTickets,
            currentRecords: store.openTicketCount
        )
        let newReports = AdminSampleTotals.adjusted(
            AdminSampleTotals.newReports,
            initialRecords: AdminSampleTotals.initialNewReports,
            currentRecords: store.newReportCount
        )
        let pendingTutors = store.pendingTutorCount

        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                header

                LazyVGrid(columns: columns, spacing: 10) {
                    AdminStatCard(value: totalUsers.formatted(), label: "Total users")
                    AdminStatCard(value: activeThisWeek.formatted(), label: "Active this week")
                    AdminStatCard(value: openTickets.formatted(), label: "Open tickets")
                    AdminStatCard(value: pendingTutors.formatted(), label: "Pending tutors")
                }

                AdminSection("Needs attention") {
                    AdminNavRow(title: "Support tickets", badge: "\(openTickets) open", route: .support)
                    AdminDivider()
                    AdminNavRow(title: "Reported content", badge: "\(newReports) new", route: .reportedContent)
                    AdminDivider()
                    AdminNavRow(title: "Tutor approval", badge: "\(pendingTutors) pending", route: .tutorApproval)
                }

                AdminSection("Manage & insights") {
                    AdminNavRow(title: "User management", route: .userManagement)
                    AdminDivider()
                    AdminNavRow(title: "Filter users by role", route: .filterUsers)
                    AdminDivider()
                    AdminNavRow(title: "Performance", route: .performance)
                    AdminDivider()
                    AdminNavRow(title: "User activity", route: .activity)
                }
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    // mascot + "Hello, Layla" + sample data tag (no settings button, Settings is in More)
    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 11) {
                AdminMascot()
                Text("Hello, \(store.firstName)")
                    .font(AdminFont.title2)
                    .foregroundStyle(AdminTheme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            AdminContextTag("Admin dashboard · Sample data")
        }
        .padding(.top, 3)
        .padding(.bottom, 4)
    }
}

// MARK: - Mascot

// The StudyVerse mascot from our Figma file, shown next to "Hello, Layla".
// The picture is StudyVerseMascot.png in Views/Admin/Resources (same as in Figma).
struct AdminMascot: View {
    var size: CGFloat = AdminTheme.mascotSize

    var body: some View {
        Group {
            if let image = UIImage(named: "StudyVerseMascot") {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                // if the picture is missing, keep the space so nothing breaks
                AdminTheme.blue
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: AdminTheme.tagRadius, style: .continuous))
        .accessibilityLabel("StudyVerse mascot")
    }
}
