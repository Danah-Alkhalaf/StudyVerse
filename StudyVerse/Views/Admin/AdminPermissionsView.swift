import SwiftUI

// Admin Permissions: which admin can do what (AdminPermission in AdminModel.swift).
//
// Lists every admin account (live, from AdminStore.adminAccounts). Tapping one opens a
// sheet with a switch per permission; Save writes users/{uid}.adminPermissions through
// AdminService.setAdminPermissions (AdminService+Permissions.swift).
// Needs the Manage Settings permission (AdminTabView gates the route).
// An admin without the field has all permissions, so existing admins keep their access.
// Your own Manage Settings can't be turned off, so at least one admin always keeps it.

struct AdminPermissionsView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminOverlayCenter.self) private var overlays

    var body: some View {
        let admins = store.adminAccounts

        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                AdminScreenHeader(title: "Admin Permissions")
                AdminContextTag("Live data · \(admins.count.formatted()) \(admins.count == 1 ? "admin" : "admins")")

                Text("Choose what each admin can open and change. Screens an admin has no permission for show \"You don't have access\".")
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)

                if admins.isEmpty {
                    AdminEmptyState(
                        title: "No admins found",
                        message: "Admin accounts appear here once they load.",
                        systemImage: "person.2"
                    )
                } else {
                    VStack(spacing: 8) {
                        ForEach(admins, id: \.id) { admin in
                            row(admin)
                        }
                    }
                }
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func row(_ admin: AdminModel) -> some View {
        let isMe = admin.id == store.currentAdmin?.id
        var chips = [AdminChipItem(
            text: admin.hasAllPermissions
                ? "All permissions"
                : "\(admin.permissions.count) of \(AdminPermission.allCases.count) permissions",
            style: admin.hasAllPermissions ? .filled : .soft
        )]
        if isMe { chips.append(AdminChipItem(text: "You")) }

        return Button {
            showSheet(for: admin, isMe: isMe)
        } label: {
            HStack(alignment: .center, spacing: 8) {
                AdminRecordHeader(avatarName: admin.fullName,
                                  title: admin.fullName,
                                  subtitle: admin.email,
                                  chips: chips)
                    .frame(maxWidth: .infinity, alignment: .leading)
                AdminIcon(AdminIcons.chevronRight)
            }
            .padding(.leading, 11)
            .padding(.trailing, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens this admin's permissions")
    }

    private func showSheet(for admin: AdminModel, isMe: Bool) {
        overlays.sheet(title: isMe ? "Your permissions" : admin.fullName) {
            AdminPermissionsSheet(admin: admin, isMe: isMe)
        }
    }
}

// MARK: - Edit sheet

private struct AdminPermissionsSheet: View {
    let admin: AdminModel
    let isMe: Bool

    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var selected: Set<AdminPermission>
    @State private var isSaving = false
    @State private var submitError: String?

    init(admin: AdminModel, isMe: Bool) {
        self.admin = admin
        self.isMe = isMe
        _selected = State(initialValue: admin.permissions)
    }

    private var hasChanges: Bool { selected != admin.permissions }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                ForEach(Array(AdminPermission.allCases.enumerated()), id: \.element) { index, permission in
                    if index > 0 { AdminDivider() }
                    toggle(permission)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))

            if isMe {
                Text("You can't turn off your own Manage Settings, so at least one admin can always change permissions.")
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)
            }

            if let submitError {
                Text(submitError)
                    .font(AdminFont.footnote)
                    .foregroundStyle(.red)
            }

            AdminSheetButtons(primaryTitle: isSaving ? "Saving..." : "Save",
                              isEnabled: hasChanges && !isSaving) {
                save()
            }
        }
    }

    private func toggle(_ permission: AdminPermission) -> some View {
        let isLocked = isMe && permission == .manageSettings
        return Toggle(isOn: Binding(
            get: { selected.contains(permission) },
            set: { isOn in
                if isOn { selected.insert(permission) } else { selected.remove(permission) }
            }
        )) {
            Label(permission.displayName, systemImage: permission.systemImage)
                .font(AdminFont.body)
                .foregroundStyle(AdminTheme.text)
        }
        .tint(AdminTheme.indigo)
        .disabled(isLocked || isSaving)
        .frame(minHeight: 44)
    }

    private func save() {
        guard let uid = admin.id else { return }
        isSaving = true
        submitError = nil
        let permissions = selected
        Task {
            do {
                try await AdminService.shared.setAdminPermissions(permissions, forAdmin: uid)
                overlays.dismiss()
                overlays.toast("Permissions saved")
            } catch {
                submitError = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again."
            }
            isSaving = false
        }
    }
}
