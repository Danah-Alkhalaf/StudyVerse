import Foundation
import Observation
import SwiftUI

// Everything for the User Management task in one file:
// the screen, its view model, the user search and the add/edit user form.

// MARK: - User Management screen

// User Management (Figma frame "02 Admin User Management").
// The admin can search users, switch between role tabs, open a user card,
// edit a user, change their role, reset their password, deactivate/activate
// them and add a new user. It uses the Figma pop-ups and toasts.
struct UserManagementView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var viewModel = UserManagementViewModel()

    private var selectedUser: ManagedUser? {
        store.user(withID: viewModel.expandedUserID)
    }

    var body: some View {
        let users = viewModel.visibleUsers(from: store.users)
        let totalUsers = store.users.count

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AdminScreenHeader(title: "User Management")
                    .padding(.bottom, 1)

                AdminContextTag("\(totalUsers.formatted()) users")
                    .padding(.bottom, 12)

                AdminSegmented(
                    UserManagementViewModel.RoleFilter.allCases,
                    selection: $viewModel.roleFilter
                ) { $0.rawValue }
                    .padding(.bottom, 10)

                AdminSearchField(text: $viewModel.searchText, prompt: "Search name or email") {
                    NavigationLink(value: AdminRoute.filterUsers) {
                        AdminFiltersLabel()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Filters")
                }
                .padding(.bottom, 12)

                if users.isEmpty {
                    AdminEmptyState(
                        title: "No results",
                        message: "No users match “\(viewModel.searchText)”.",
                        systemImage: "magnifyingglass"
                    )
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(users) { user in
                            userCard(user)
                        }
                    }
                }
            }
            .adminContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
    }

    // MARK: - Card

    private func userCard(_ user: ManagedUser) -> some View {
        let isExpanded = viewModel.expandedUserID == user.id
        return AdminExpandableCard(
            isExpanded: isExpanded,
            onToggle: { viewModel.toggle(user.id) },
            avatarName: user.name,
            title: user.name,
            subtitle: user.email,
            chips: [
                AdminChipItem(text: user.role.rawValue),
                AdminChipItem(text: user.status.rawValue, style: user.status == .active ? .filled : .warning),
            ],
            trailing: isExpanded ? nil : user.lastActiveAt.adminAgo
        ) {
            VStack(alignment: .leading, spacing: 2) {
                AdminLabeledValue("Registered", value: user.registeredAt.adminLongDate)
                AdminLabeledValue("Last active", value: user.lastActiveAt.adminRelative)
                if user.role == .student {
                    AdminLabeledValue("Enrolled courses", value: "\(user.enrolledCourses)")
                } else if user.role == .tutor {
                    AdminLabeledValue("Courses taught", value: "\(user.enrolledCourses)")
                }
                AdminCardActions {
                    AdminActionChip("Edit profile") { showEditSheet(for: user) }
                    AdminActionChip("Change role") { showRoleMenu(for: user) }
                    AdminActionChip("Reset password") { confirmResetPassword(for: user) }
                }
                .padding(.top, 4)
            }
        }
    }

    // MARK: - Bottom bar (Figma Action Bar "Preset=Users")

    private var actionBar: some View {
        AdminActionBar {
            Button("Edit") {
                if let user = selectedUser { showEditSheet(for: user) }
            }
            .buttonStyle(.admin)
            .frame(maxWidth: 92)
            .disabled(selectedUser == nil)

            Button(selectedUser?.status == .inactive ? "Activate" : "Deactivate") {
                guard let user = selectedUser else { return }
                if user.status == .inactive {
                    store.setStatus(.active, forUser: user.id)
                    overlays.toast("User activated")
                } else {
                    confirmDeactivate(user)
                }
            }
            .buttonStyle(.admin)
            .frame(maxWidth: 120)
            .disabled(selectedUser == nil)

            Button("Add User") { showAddSheet() }
                .buttonStyle(.adminProminent)
        }
    }

    // MARK: - Pop-ups

    // Creates a real account (second Firebase app, so the admin stays signed in).
    // The sheet stays open with a loading button until it works, errors show inside the sheet.
    private func showAddSheet() {
        overlays.sheet(title: "Add User") {
            UserFormView(mode: .add, onSave: { _, _, _, _ in }, onAdd: { name, email, role, status in
                let error = await store.addUser(name: name, email: email, role: role, status: status)
                if error == nil { overlays.toast("User added. A password email was sent.") }
                return error
            })
        }
    }

    private func showEditSheet(for user: ManagedUser) {
        overlays.sheet(title: "Edit User") {
            UserFormView(mode: .edit(user)) { name, email, role, status in
                var updated = user
                updated.name = name
                updated.email = email
                updated.role = role
                updated.status = status
                store.updateUser(updated)
                overlays.toast("User updated")
            }
        }
    }

    private func showRoleMenu(for user: ManagedUser) {
        overlays.menu(
            options: ManagedUser.Role.allCases.map(\.rawValue),
            selected: user.role.rawValue
        ) { choice in
            guard let role = ManagedUser.Role(rawValue: choice) else { return }
            store.setRole(role, forUser: user.id)
            overlays.toast("Role updated")
        }
    }

    private func confirmResetPassword(for user: ManagedUser) {
        overlays.confirm(
            title: "Reset password?",
            message: "A password reset link will be sent to this user.",
            actionTitle: "Send link"
        ) {
            store.sendPasswordReset(to: user)
            overlays.toast("Password reset link sent")
        }
    }

    private func confirmDeactivate(_ user: ManagedUser) {
        overlays.confirm(
            title: "Deactivate this user?",
            message: "They won't be able to sign in until the account is reactivated.",
            actionTitle: "Deactivate"
        ) {
            store.setStatus(.inactive, forUser: user.id)
            overlays.toast("User deactivated")
        }
    }
}

// MARK: - User search

// checks if a user's name or email contains the search text (not case sensitive)
enum UserSearch {
    static func matches(_ user: ManagedUser, query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        return user.name.localizedCaseInsensitiveContains(query)
            || user.email.localizedCaseInsensitiveContains(query)
    }
}

// MARK: - View model

// keeps the screen state: selected role tab, search text and which card is open
@MainActor
@Observable
final class UserManagementViewModel {
    enum RoleFilter: String, CaseIterable, Hashable {
        case all = "All"
        case students = "Students"
        case tutors = "Tutors"
        case admins = "Admins"

        var role: ManagedUser.Role? {
            switch self {
            case .all: nil
            case .students: .student
            case .tutors: .tutor
            case .admins: .admin
            }
        }
    }

    var roleFilter: RoleFilter = .all
    var searchText = ""
    var expandedUserID: ManagedUser.ID?
    var toast: String?

    // sheets and dialogs
    var isAddingUser = false
    var editingUser: ManagedUser?
    var isChangingRole = false
    var isConfirmingDeactivate = false

    func visibleUsers(from users: [ManagedUser]) -> [ManagedUser] {
        users
            .filter { user in
                let roleMatches = roleFilter.role.map { user.role == $0 } ?? true
                return roleMatches && UserSearch.matches(user, query: searchText)
            }
            .sorted { $0.lastActiveAt > $1.lastActiveAt }
    }

    func toggle(_ id: ManagedUser.ID) {
        expandedUserID = expandedUserID == id ? nil : id
    }
}

// MARK: - Add / Edit user form

// The content of the "Add User" and "Edit User" sheets from Figma.
// It checks the name and email before saving and shows an error if they are wrong.
struct UserFormView: View {
    enum Mode {
        case add
        case edit(ManagedUser)
    }

    let mode: Mode
    let onSave: (_ name: String, _ email: String, _ role: ManagedUser.Role, _ status: ManagedUser.Status) -> Void
    // add mode only: async create, returns nil on success or an error message
    let onAdd: (@MainActor (_ name: String, _ email: String, _ role: ManagedUser.Role, _ status: ManagedUser.Status) async -> String?)?

    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var name = ""
    @State private var email = ""
    @State private var role: ManagedUser.Role = .student
    @State private var status: ManagedUser.Status = .active
    @State private var showErrors = false
    @State private var isSaving = false
    @State private var submitError: String?

    init(
        mode: Mode,
        onSave: @escaping (_ name: String, _ email: String, _ role: ManagedUser.Role, _ status: ManagedUser.Status) -> Void,
        onAdd: (@MainActor (_ name: String, _ email: String, _ role: ManagedUser.Role, _ status: ManagedUser.Status) async -> String?)? = nil
    ) {
        self.mode = mode
        self.onSave = onSave
        self.onAdd = onAdd
        if case .edit(let user) = mode {
            _name = State(initialValue: user.name)
            _email = State(initialValue: user.email)
            _role = State(initialValue: user.role)
            _status = State(initialValue: user.status)
        }
    }

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var nameError: String? {
        trimmedName.count < 2 ? "Enter the user's full name." : nil
    }

    private var emailError: String? {
        let parts = trimmedEmail.split(separator: "@")
        let isValid = parts.count == 2 && parts[1].contains(".") && !trimmedEmail.contains(" ")
        return isValid ? nil : "Enter a valid email address."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                AdminTextField(placeholder: "Name", text: $name, capitalization: .words)
                if showErrors, let nameError {
                    errorText(nameError)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                AdminTextField(placeholder: "Email", text: $email, keyboard: .emailAddress, capitalization: .never)
                    .disabled(isEditing)          // the login email can't be changed from here
                    .opacity(isEditing ? 0.6 : 1)
                if isEditing {
                    Text("Email can only be changed by the user.")
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                        .padding(.leading, 14)
                }
                if showErrors, let emailError {
                    errorText(emailError)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Role")
                    .font(AdminFont.subheadlineBold)
                    .foregroundStyle(AdminTheme.text)
                AdminFlowLayout {
                    ForEach(ManagedUser.Role.allCases) { option in
                        AdminFilterChip(title: option.rawValue, isSelected: role == option) {
                            role = option
                        }
                    }
                }
                Text("Status")
                    .font(AdminFont.subheadlineBold)
                    .foregroundStyle(AdminTheme.text)
                    .padding(.top, 4)
                AdminFlowLayout {
                    ForEach(ManagedUser.Status.allCases, id: \.self) { option in
                        AdminFilterChip(title: option.rawValue, isSelected: status == option) {
                            status = option
                        }
                    }
                }
            }

            if !isEditing {
                Text("The user receives an email with a link to set their password.")
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)
            }

            if let submitError {
                errorText(submitError)
            }

            AdminSheetButtons(primaryTitle: isSaving ? "Adding..." : (isEditing ? "Save" : "Add User"),
                              isEnabled: !isSaving) {
                guard nameError == nil, emailError == nil else {
                    withAnimation { showErrors = true }
                    return
                }
                if let onAdd, !isEditing {
                    isSaving = true
                    submitError = nil
                    let (n, e, r, st) = (trimmedName, trimmedEmail, role, status)
                    Task {
                        let error = await onAdd(n, e, r, st)
                        isSaving = false
                        if let error {
                            submitError = error
                        } else {
                            overlays.dismiss()
                        }
                    }
                    return
                }
                overlays.dismiss()
                onSave(trimmedName, trimmedEmail, role, status)
            }
        }
    }

    private func errorText(_ text: String) -> some View {
        Text(text)
            .font(AdminFont.footnote)
            .foregroundStyle(.red)
            .padding(.leading, 14)
    }
}
