import SwiftUI

/// Contact Info for another user, styled like the StudyVerse design. (Task: 24 Nov)
struct ContactInfoView: View {
    /// true when opened from your chat with this person — then "Message" just goes back.
    let isInsideChat: Bool

    @State private var viewModel: ContactInfoViewModel
    @State private var openedChat: ChatModel?
    @State private var showChat = false
    @State private var showReport = false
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
            LinearGradient(colors: [Color.svTealLight, Color.white], startPoint: .top, endPoint: .bottom)
                .frame(height: 320)
                .ignoresSafeArea()
        }
        .background(Color.white)
        .navigationTitle("Contact Info")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.load() }
        .navigationDestination(isPresented: $showChat) {
            if let openedChat {
                DirectMessageView(chat: openedChat)
            }
        }
        .overlay {
            if viewModel.isOpening {
                ProgressView()
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .alert("Something went wrong", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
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
            AvatarView(name: user.handle, size: AvatarSize.large)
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

    // Message works; View Profile and Mute are shown like the design but not built yet
    private var actionButtons: some View {
        HStack(spacing: 10) {
            actionButton("Message", icon: "bubble.left", filled: true, enabled: true) {
                message()
            }
            actionButton("View Profile", icon: "person", filled: false, enabled: false) {}
            actionButton("Mute", icon: "bell", filled: false, enabled: false) {}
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
        .accessibilityHint(enabled ? "" : "Coming soon")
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
            comingSoonRow("Block \(user.handle)", icon: "nosign")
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
