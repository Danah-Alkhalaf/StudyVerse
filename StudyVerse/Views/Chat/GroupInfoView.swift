import SwiftUI

/// Group Info: name, members (with Tutor / Group Admin badges), leave or delete the group.
/// Opened by tapping the group's header or ⓘ in the conversation. (Task: 27 Nov, GroupChatView)
struct GroupInfoView: View {
    let viewModel: ChatViewModel
    let onLeftGroup: () -> Void      // closes the conversation after leaving / deleting

    @State private var showAllMembers = false
    @State private var confirmLeave = false
    @State private var confirmDelete = false
    @State private var isWorking = false
    @State private var errorMessage: String?

    private var members: [String] { viewModel.sortedMemberIds }
    private var visibleMembers: [String] { showAllMembers ? members : Array(members.prefix(4)) }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                actionButtons
                membersSection
                bottomActions
            }
            .padding()
        }
        .foregroundStyle(Color.svPurple)
        .navigationTitle("Group Info")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Leave \(viewModel.title)?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Leave Group", role: .destructive) { Task { await leave() } }
        } message: {
            Text("You won't get messages from this group anymore.")
        }
        .confirmationDialog("Delete \(viewModel.title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Group", role: .destructive) { Task { await delete() } }
        } message: {
            Text("This removes the group and its messages for everyone. This can't be undone.")
        }
        .alert("Something went wrong", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .overlay {
            if isWorking {
                ProgressView()
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 6) {
            AvatarView(name: viewModel.title, isGroup: true, size: 88)
            Text(viewModel.title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text(viewModel.subtitle)
                .font(.subheadline)
                .foregroundStyle(Color.svSecondary)
        }
    }

    // Add Members / Mute / Search — shown like the design, not working yet
    private var actionButtons: some View {
        HStack(spacing: 10) {
            comingSoonAction("Add Members", icon: "person.badge.plus")
            comingSoonAction("Mute", icon: "bell")
            comingSoonAction("Search", icon: "magnifyingglass")
        }
    }

    private func comingSoonAction(_ title: String, icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
            Text(title)
                .font(.caption.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 14))
        .opacity(0.5)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Coming soon")
    }

    // MARK: - Members

    private var membersSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Members")
                .font(.headline)
                .padding(.bottom, 4)

            ForEach(visibleMembers, id: \.self) { id in
                GroupMemberRow(
                    title: id == viewModel.currentUserId ? "You" : viewModel.handle(for: id),
                    avatarName: viewModel.handle(for: id),
                    isTutor: viewModel.isTutor(id),
                    isAdmin: viewModel.chat.isAdmin(id)
                )
                Divider()
                    .padding(.leading, 50)
            }

            if members.count > 4 {
                Button(showAllMembers ? "Show less" : "View all \(members.count) members") {
                    showAllMembers.toggle()
                }
                .font(.subheadline.weight(.semibold))
                .padding(.top, 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Report / Leave / Delete

    private var bottomActions: some View {
        VStack(spacing: 0) {
            Divider()
            rowLabel("Report Group (coming soon)", icon: "flag")   // 29 Nov: report task
                .foregroundStyle(Color.svSecondary)
            Divider()
            Button {
                confirmLeave = true
            } label: {
                rowLabel("Leave Group", icon: "rectangle.portrait.and.arrow.right")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.red)

            if viewModel.isCurrentUserAdmin {
                Divider()
                Button {
                    confirmDelete = true
                } label: {
                    rowLabel("Delete Group", icon: "trash")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
            }
        }
    }

    private func rowLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 24)
            Text(title)
                .font(.subheadline.weight(.semibold))
            Spacer()
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func leave() async {
        isWorking = true
        defer { isWorking = false }
        if await viewModel.leaveGroup() {
            onLeftGroup()
        } else {
            errorMessage = "Couldn't leave the group. Check your connection and try again."
        }
    }

    private func delete() async {
        isWorking = true
        defer { isWorking = false }
        if await viewModel.deleteGroup() {
            onLeftGroup()
        } else {
            errorMessage = "Couldn't delete the group. Check your connection and try again."
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }
}
