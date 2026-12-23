import SwiftUI

/// Contact Info for another user, styled like the StudyVerse design. (Task: 24 Nov)
struct ContactInfoView: View {
    /// true when opened from your chat with this person — then "Message" just goes back.
    let isInsideChat: Bool

    @State private var viewModel: ContactInfoViewModel
    @State private var openedChat: ChatModel?
    @State private var showChat = false
    @State private var showReport = false
    @State private var showProfile = false
    @State private var confirmBlock = false
    @State private var isBlocking = false
    @State private var blockError: String?
    @Environment(\.dismiss) private var dismiss

    init(userId: String, isInsideChat: Bool = false) {
        self.isInsideChat = isInsideChat
        _viewModel = State(initialValue: ContactInfoViewModel(userId: userId, currentUserId: CurrentUser.id))
    }

    var body: some View {
        screen.hidesFloatingTabBar()      // no navbar inside chats (like WhatsApp)
    }

    @ViewBuilder
    private var screen: some View {
        Group {
            if viewModel.isLoading {
                ProgressView()
            } else if let user = viewModel.user {
                content(for: user)
            } else {
                ContentUnavailableView(
                    "Couldn't load contact",
                    systemImage: "person.crop.circle.badge.exclamationmark",
                    description: Text("Check your connection and try again.")
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(alignment: .top) {
            // Soft teal fade at the top, like the design
            LinearGradient(colors: [Color.svTealLight, Color.svSheet], startPoint: .top, endPoint: .bottom)
                .frame(height: 320)
                .ignoresSafeArea()
        }
        .background(Color.svSheet)
        .navigationTitle("Contact Info")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            BlockList.shared.start()
            await viewModel.load()
        }
        .navigationDestination(isPresented: $showChat) {
            if let openedChat {
                DirectMessageView(chat: openedChat)
            }
        }
        .navigationDestination(isPresented: $showProfile) {
            // Maira's read-only profile (avatar, level, XP, badges, courses)
            UserProfileView(userId: viewModel.userId)
                .hidesFloatingTabBar()
        }
        .overlay {
            if viewModel.isOpening {
                ProgressView()
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .studyPopup(isPresented: errorBinding,
                    icon: "exclamationmark.triangle",
                    title: "Something went wrong",
                    message: viewModel.errorMessage ?? "",
                    actionTitle: "OK",
                    cancelTitle: nil)
    }

    // MARK: - Content

    private func content(for user: ChatUser) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header(for: user)
                actionButtons
                sharedGroupsSection
                privacySection(for: user)
            }
            .padding()
        }
        .foregroundStyle(Color.svPurple)
    }

    private func header(for user: ChatUser) -> some View {
        VStack(spacing: 6) {
            Button { showProfile = true } label: {
                AvatarView(name: user.handle, size: AvatarSize.large, avatar: user.avatar)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View \(user.handle)'s profile")
            Text(user.handle)
                .font(.svProfileName)
                .padding(.top, 6)
            Text(details(for: user))
                .font(.svDetails)
                .foregroundStyle(Color.svSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    /// "Test Student · Student"
    private func details(for user: ChatUser) -> String {
        [user.fullName, user.role.capitalized]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    // Mute needs a chat to mute, so it's off until you've started one with this person
    private var actionButtons: some View {
        HStack(spacing: 10) {
            actionButton("Message", icon: "bubble.left", filled: true, enabled: true) {
                message()
            }
            actionButton("View Profile", icon: "person", filled: false, enabled: true) {
                showProfile = true
            }
            actionButton(viewModel.isMuted ? "Unmute" : "Mute",
                         icon: viewModel.isMuted ? "bell.slash" : "bell",
                         filled: false, enabled: viewModel.directChat != nil) {
                Task { await viewModel.toggleMute() }
            }
        }
    }

    private func actionButton(_ title: String, icon: String, filled: Bool, enabled: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title3)
                Text(title)
                    .font(.svAction)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(filled ? Color.white : Color.svPurple)
            .background(filled ? Color.svPurple : Color.svTeal, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityHint(enabled ? "" : "Send a message first")
    }

    // MARK: - Shared groups

    private var sharedGroupsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Shared groups")
                    .font(.svSectionTitle)
                Spacer()
                Text("\(viewModel.sharedGroups.count)")
                    .font(.svMetaBold)
            }
            .padding(.bottom, 4)

            if viewModel.sharedGroups.isEmpty {
                Text("No groups in common yet.")
                    .font(.svRowSubtitle)
                    .foregroundStyle(Color.svSecondary)
                    .padding(.vertical, 8)
            }

            ForEach(viewModel.sharedGroups) { group in
                NavigationLink {
                    DirectMessageView(chat: group)
                } label: {
                    HStack(spacing: 12) {
                        AvatarView(name: group.groupName ?? "Group", isGroup: true, size: AvatarSize.medium,
                                   photo: group.groupPhoto)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.groupName ?? "Group chat")
                                .font(.svRowTitle)
                            Text("\(group.memberCount) members")
                                .font(.svRowSubtitle)
                                .foregroundStyle(Color.svSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.svMeta)
                            .foregroundStyle(Color.svSecondary)
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Divider()
                    .padding(.leading, AvatarSize.medium + 12)
            }
        }
    }

    // MARK: - Privacy

    private func privacySection(for user: ChatUser) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Privacy")
                .font(.svSectionTitle)
                .padding(.bottom, 4)
            Divider()
            blockRow(for: user)
            Divider()
                .padding(.leading, 36)
            Button {
                showReport = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "flag")
                        .frame(width: 24)
                    Text("Report User")
                        .font(.svAction)
                    Spacer()
                }
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider()
        }
        .sheet(isPresented: $showReport) {
            ReportSheet(kind: .user, targetId: user.id, targetName: user.handle)
        }
    }

    // MARK: - Block / Unblock

    private func blockRow(for user: ChatUser) -> some View {
        let isBlocked = BlockList.shared.isBlocked(user.id)
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                if isBlocked { setBlocked(false, user: user) } else { confirmBlock = true }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: isBlocked ? "checkmark.circle" : "nosign")
                        .frame(width: 24)
                    Text(isBlocked ? "Unblock \(user.handle)" : "Block \(user.handle)")
                        .font(.svAction)
                    Spacer()
                    if isBlocking { ProgressView() }
                }
                .foregroundStyle(isBlocked ? Color.svPurple : Color.red)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isBlocking)

            if let blockError {
                Text(blockError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.bottom, 8)
            }
        }
        .studyPopup(isPresented: $confirmBlock,
                    icon: "nosign",
                    title: "Block \(user.handle)?",
                    message: "Your chat with them will be hidden and they won't appear when you start a new chat. They won't be told. You can unblock them any time.",
                    actionTitle: "Block") { setBlocked(true, user: user) }
    }

    private func setBlocked(_ blocked: Bool, user: ChatUser) {
        Task {
            isBlocking = true
            defer { isBlocking = false }
            do {
                if blocked {
                    try await BlockList.shared.block(user.id)
                } else {
                    try await BlockList.shared.unblock(user.id)
                }
                blockError = nil
            } catch {
                blockError = "Couldn't \(blocked ? "block" : "unblock") \(user.handle). Check your connection and try again."
            }
        }
    }

    private func comingSoonRow(_ title: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 24)
            Text(title)
                .font(.svAction)
            Spacer()
        }
        .padding(.vertical, 14)
        .opacity(0.5)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Coming soon")
    }

    // MARK: - Actions

    private func message() {
        if isInsideChat {
            dismiss()   // you came from the chat — just go back to it
            return
        }
        Task {
            if let chat = await viewModel.openDirectChat() {
                openedChat = chat
                showChat = true
            }
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }
}
