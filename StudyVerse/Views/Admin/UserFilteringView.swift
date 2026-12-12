import Observation
import SwiftUI

// Filter Users (Figma frame "10 Admin Filter Users"):
// role tiles, role distribution, search, account status and registration date chips.
// Works on the live user list in AdminStore (no extra Firestore reads).

// MARK: - View model

@MainActor
@Observable
final class UserFilteringViewModel {
    enum StatusFilter: String, CaseIterable, Hashable {
        case all = "All"
        case active = "Active"
        case inactive = "Inactive"
    }

    enum RegisteredFilter: String, CaseIterable, Hashable {
        case anyTime = "Any time"
        case last30Days = "Last 30 days"
        case last90Days = "Last 90 days"
        case thisYear = "This year"
        case customRange = "Custom range"
    }

    /// nil means every role.
    var selectedRole: ManagedUser.Role?
    var searchText = ""
    var status: StatusFilter = .all
    var registered: RegisteredFilter = .anyTime
    var customStart: Date = .adminDaysAgo(30)
    var customEnd: Date = .now
    var isShowingResults = false

    var hasActiveFilters: Bool {
        selectedRole != nil || !searchText.isEmpty || status != .all || registered != .anyTime
    }

    func toggleRole(_ role: ManagedUser.Role) {
        selectedRole = selectedRole == role ? nil : role
    }

    func results(from users: [ManagedUser]) -> [ManagedUser] {
        users
            .filter { user in
                let roleMatches = selectedRole.map { user.role == $0 } ?? true
                let statusMatches: Bool = switch status {
                case .all: true
                case .active: user.status == .active
                case .inactive: user.status == .inactive
                }
                return roleMatches
                    && statusMatches
                    && matchesRegistered(user.registeredAt)
                    && UserSearch.matches(user, query: searchText)
            }
            .sorted { $0.registeredAt > $1.registeredAt }
    }

    func matchesRegistered(_ date: Date) -> Bool {
        let calendar = Calendar.current
        switch registered {
        case .anyTime:
            return true
        case .last30Days:
            return date >= .adminDaysAgo(30)
        case .last90Days:
            return date >= .adminDaysAgo(90)
        case .thisYear:
            return calendar.isDate(date, equalTo: .now, toGranularity: .year)
        case .customRange:
            // whole days, both ends included (the order of the two dates doesn't matter)
            let start = calendar.startOfDay(for: min(customStart, customEnd))
            let endDay = calendar.startOfDay(for: max(customStart, customEnd))
            let end = calendar.date(byAdding: .day, value: 1, to: endDay) ?? endDay
            return date >= start && date < end
        }
    }

    /// "38 tutors match", "1 user matches".
    func matchTitle(count: Int) -> String {
        let noun: String
        if let selectedRole {
            noun = count == 1 ? selectedRole.rawValue.lowercased() : selectedRole.plural.lowercased()
        } else {
            noun = count == 1 ? "user" : "users"
        }
        return "\(count) \(noun) \(count == 1 ? "matches" : "match")"
    }

    func reset() {
        selectedRole = nil
        searchText = ""
        status = .all
        registered = .anyTime
        customStart = .adminDaysAgo(30)
        customEnd = .now
    }
}

// MARK: - Screen

struct UserFilteringView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var viewModel = UserFilteringViewModel()

    var body: some View {
        let results = viewModel.results(from: store.users)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AdminScreenHeader(title: "Filter Users")
                    .padding(.bottom, 1)

                AdminContextTag("Live data · \(store.users.count.formatted()) users")
                    .padding(.bottom, 12)

                roleTiles
                    .padding(.bottom, 10)

                distribution
                    .padding(.bottom, 8)

                AdminSearchField(text: $viewModel.searchText, prompt: "Search name or email")
                    .padding(.bottom, 10)

                filterCard
                    .padding(.bottom, 12)

                Text(viewModel.matchTitle(count: results.count))
                    .font(AdminFont.headline)
                    .foregroundStyle(AdminTheme.text)
                    .padding(.bottom, 6)

                if results.isEmpty {
                    AdminEmptyState(
                        title: "No matching users",
                        message: "Try a different role, status or date range.",
                        systemImage: "person.crop.circle.badge.questionmark"
                    )
                } else {
                    // a short preview here, the full list opens with "Show N Results"
                    LazyVStack(spacing: 10) {
                        ForEach(results.prefix(5)) { user in
                            AdminUserSummaryRow(user: user)
                        }
                    }
                    if results.count > 5 {
                        Text("+ \(results.count - 5) more")
                            .font(AdminFont.footnote)
                            .foregroundStyle(AdminTheme.secondaryText)
                            .padding(.top, 8)
                    }
                }
            }
            .adminContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AdminActionBar {
                Button("Reset") {
                    withAnimation { viewModel.reset() }
                }
                .buttonStyle(.admin)
                .frame(maxWidth: 92)
                .disabled(!viewModel.hasActiveFilters)

                Button("Show \(results.count) Results") {
                    viewModel.isShowingResults = true
                }
                .buttonStyle(.adminProminent)
                .disabled(results.isEmpty)
            }
        }
        .navigationDestination(isPresented: $viewModel.isShowingResults) {
            AdminUserListView(title: viewModel.matchTitle(count: results.count), users: results)
                .adminAboveNavbar()
        }
    }

    // MARK: - Role tiles (selected = Indigo border; tap again to show every role)

    private var roleTiles: some View {
        HStack(spacing: 11) {
            ForEach(ManagedUser.Role.allCases) { role in
                Button {
                    withAnimation(.snappy(duration: 0.25)) { viewModel.toggleRole(role) }
                } label: {
                    AdminStatCard(
                        value: store.userCount(role).formatted(),
                        label: role.plural,
                        isSelected: viewModel.selectedRole == role
                    )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(viewModel.selectedRole == role ? .isSelected : [])
                .accessibilityHint("Shows only \(role.plural.lowercased())")
            }
        }
    }

    // MARK: - Role distribution bar

    private var distribution: some View {
        let roles = ManagedUser.Role.allCases
        let totals = roles.map { store.userCount($0) }
        let sum = max(totals.reduce(0, +), 1)
        let shares = totals.map { Double($0) / Double(sum) }
        let caption = zip(roles, shares)
            .map { "\($0.plural) \($1.formatted(.percent.precision(.fractionLength(0))))" }
            .joined(separator: " · ")
        let colors: [Color] = [AdminTheme.muted, AdminTheme.indigo, AdminTheme.indigo.opacity(0.6)]

        return VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                let available = max(proxy.size.width - 3, 0)
                HStack(spacing: 1.5) {
                    ForEach(Array(shares.enumerated()), id: \.offset) { index, share in
                        Rectangle()
                            .fill(colors[index % colors.count])
                            .frame(width: available * share)
                    }
                }
            }
            .frame(height: 10)
            .background(AdminTheme.divider)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))

            Text("Role distribution: \(caption)")
                .font(AdminFont.footnote)
                .foregroundStyle(AdminTheme.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Role distribution: \(caption)")
    }

    // MARK: - Filter card (Account status + Registered)

    private var filterCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text("Account status")
                    .font(AdminFont.headline)
                    .foregroundStyle(AdminTheme.text)
                Spacer()
                Button {
                    withAnimation { viewModel.reset() }
                } label: {
                    Text("Clear all")
                        .font(AdminFont.footnoteSemibold)
                        .foregroundStyle(AdminTheme.text)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 2)
                        .background(AdminTheme.blue, in: RoundedRectangle(cornerRadius: AdminTheme.tagRadius, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.hasActiveFilters)
                .opacity(viewModel.hasActiveFilters ? 1 : 0.45)
            }
            .padding(.bottom, 4)

            AdminFlowLayout(spacing: 7, lineSpacing: 9) {
                ForEach(UserFilteringViewModel.StatusFilter.allCases, id: \.self) { filter in
                    AdminFilterChip(title: filter.rawValue, isSelected: viewModel.status == filter) {
                        viewModel.status = filter
                    }
                }
            }
            .padding(.bottom, 17)

            Text("Registered")
                .font(AdminFont.subheadlineBold)
                .foregroundStyle(AdminTheme.text)
                .padding(.bottom, 4)

            AdminFlowLayout(spacing: 7, lineSpacing: 9) {
                ForEach(UserFilteringViewModel.RegisteredFilter.allCases, id: \.self) { filter in
                    AdminFilterChip(title: filter.rawValue, isSelected: viewModel.registered == filter) {
                        viewModel.registered = filter
                        if filter == .customRange { showCustomRangeSheet() }
                    }
                }
            }

            if viewModel.registered == .customRange {
                Button {
                    showCustomRangeSheet()
                } label: {
                    Text("\(viewModel.customStart.adminLongDate) – \(viewModel.customEnd.adminLongDate)")
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                        .underline()
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
                .accessibilityHint("Changes the date range")
            }
        }
        .padding(.leading, 16.5)
        .padding(.trailing, 16)
        .padding(.top, 10.5)
        .padding(.bottom, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
    }

    private func showCustomRangeSheet() {
        overlays.sheet(title: "Custom range") {
            UserFilterCustomRangeSheet(viewModel: viewModel)
        }
    }
}

// MARK: - Custom date range (bottom sheet)

private struct UserFilterCustomRangeSheet: View {
    @Bindable var viewModel: UserFilteringViewModel
    @Environment(AdminOverlayCenter.self) private var overlays

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            DatePicker("From", selection: $viewModel.customStart, in: ...Date.now, displayedComponents: .date)
            DatePicker("To", selection: $viewModel.customEnd, in: ...Date.now, displayedComponents: .date)
            Button("Done") { overlays.dismiss() }
                .buttonStyle(.adminProminent)
                .padding(.top, 4)
        }
        .font(AdminFont.subheadline)
        .foregroundStyle(AdminTheme.text)
        .tint(AdminTheme.indigo)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(AdminTheme.aqua.opacity(0.5), in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
    }
}

// MARK: - Shared user row and list (also used by User Activity)

/// Read-only user card (Figma "User Card").
struct AdminUserSummaryRow: View {
    let user: ManagedUser
    /// Text on the right, e.g. "Joined Oct 17" (the default) or "Active 2h ago".
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            AdminRecordHeader(
                avatarName: user.name,
                title: user.name,
                subtitle: user.email,
                chips: [
                    AdminChipItem(text: user.role.rawValue),
                    AdminChipItem(text: user.status.rawValue, style: user.status == .active ? .filled : .warning),
                ]
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(trailing ?? "Joined \(user.registeredAt.adminShortDate)")
                .font(AdminFont.footnote)
                .foregroundStyle(AdminTheme.secondaryText)
                .lineLimit(1)
                .frame(minHeight: 64, alignment: .bottom)
        }
        .padding(.leading, 11)
        .padding(.trailing, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Full list of users (filter results, inactive users).
struct AdminUserListView: View {
    let title: String
    let users: [ManagedUser]
    var trailing: (ManagedUser) -> String? = { _ in nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                AdminScreenHeader(title: title)
                if users.isEmpty {
                    AdminEmptyState(title: "No users", message: "Nobody matches right now.", systemImage: "person.2")
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(users) { user in
                            AdminUserSummaryRow(user: user, trailing: trailing(user))
                        }
                    }
                }
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
    }
}
