import SwiftUI

/// Pick a student to start (or continue) a 1-to-1 chat with. (Task: 25 Nov)
struct NewMessageView: View {
    @State private var viewModel = NewMessageViewModel(currentUserId: CurrentUser.id)
    @State private var openedChat: ChatModel?
    @State private var showChat = false

    var body: some View {
        screen.hidesFloatingTabBar()      // no navbar inside chats (like WhatsApp)
    }

    @ViewBuilder
    private var screen: some View {
        VStack(spacing: 12) {
            searchBar
            content
        }
        .navigationTitle("New Message")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.load() }
        .navigationDestination(isPresented: $showChat) {
            if let openedChat {
                DirectMessageView(chat: openedChat)
            }
        }
        .overlay {
            if viewModel.isOpening {
                ProgressView("Opening chat…")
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

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }

    // MARK: - Search

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.svSecondary)
            TextField("Search students", text: $viewModel.searchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .foregroundStyle(Color.svSecondary)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
    }

    // MARK: - Lists

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView("Loading students…")
                .frame(maxHeight: .infinity)
        } else if viewModel.visibleSuggested.isEmpty && viewModel.visibleEveryone.isEmpty {
            ContentUnavailableView(
                viewModel.searchText.isEmpty ? "No students yet" : "No results for “\(viewModel.searchText)”",
                systemImage: "person.crop.circle.badge.questionmark",
                description: Text(viewModel.searchText.isEmpty
                                  ? "Students will show up here once they join StudyVerse."
                                  : "Try a different name or username.")
            )
            .frame(maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if !viewModel.visibleSuggested.isEmpty {
                        section("Suggested") {
                            ForEach(viewModel.visibleSuggested) { user in
                                StudentRow(user: user, showsChatButton: false) { open(user) }
                            }
                        }
                    }
                    if !viewModel.visibleEveryone.isEmpty {
                        section("All Students") {
                            ForEach(viewModel.visibleEveryone) { user in
                                StudentRow(user: user, showsChatButton: false) { open(user) }
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func section<Rows: View>(_ title: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.svSectionTitle)
                .foregroundStyle(Color.svPurple)
                .padding(.bottom, 4)
            rows()
        }
    }

    private func open(_ user: ChatUser) {
        Task {
            if let chat = await viewModel.openChat(with: user) {
                openedChat = chat
                showChat = true
            }
        }
    }
}

// MARK: - One student

struct StudentRow: View {
    let user: ChatUser
    let showsChatButton: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                AvatarView(name: user.handle, size: AvatarSize.medium, avatar: user.avatar)
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.handle)
                        .font(.svRowTitle)
                    if !user.username.isEmpty && !user.fullName.isEmpty {
                        Text(user.fullName)
                            .font(.svRowSubtitle)
                            .foregroundStyle(Color.svSecondary)
                    }
                }
                Spacer()
                if showsChatButton {
                    Text("Chat")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Color.svPurple, in: Capsule())
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Color.svSecondary)
                }
            }
            .foregroundStyle(Color.svPurple)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens a chat")
        .overlay(alignment: .bottom) {
            Divider().padding(.leading, AvatarSize.medium + 12)
        }
    }
}
