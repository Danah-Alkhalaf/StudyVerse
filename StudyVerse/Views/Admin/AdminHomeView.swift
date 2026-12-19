import SwiftUI
import UIKit

// The numbers are live counts from Firestore (they update when the data changes).
struct AdminHomeView: View {
    @Environment(AdminStore.self) private var store

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
    ]

    var body: some View {
        let totalUsers = store.users.count
        let activeThisWeek = store.activeThisWeekCount
        let openTickets = store.openTicketCount
        let newReports = store.newReportCount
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

                // each section only lists the screens this admin has permission for
                AdminNavSection("Needs attention", items: [
                    AdminNavItem(title: "Support tickets", badge: "\(openTickets) open", route: .support),
                    AdminNavItem(title: "Reported content", badge: "\(newReports) new", route: .reportedContent),
                    AdminNavItem(title: "Tutor approval", badge: "\(pendingTutors) pending", route: .tutorApproval),
                ])

                AdminNavSection("Manage & insights", items: [
                    AdminNavItem(title: "User management", route: .userManagement),
                    AdminNavItem(title: "Filter users by role", route: .filterUsers),
                    AdminNavItem(title: "Performance", route: .performance),
                    AdminNavItem(title: "User activity", route: .activity),
                ])
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    // mascot + "Hello, <name>" + data tag (no settings button, Settings is in More)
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
            AdminContextTag("Admin dashboard · Live data")
        }
        .padding(.top, 3)
        .padding(.bottom, 4)
    }
}

// MARK: - Mascot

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
