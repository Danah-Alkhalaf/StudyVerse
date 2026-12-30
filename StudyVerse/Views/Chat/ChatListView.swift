import SwiftUI

/// The content of the Chats tab: search, Create Group card, filter chips and the list.
/// It has no NavigationStack or title of its own — the Communication screen provides those.
struct ChatsListView: View {
    @State private var viewModel = ChatsListViewModel(currentUserId: CurrentUser.id)
    @State private var showCreateGroup = false
    @State private var createdGroup: ChatModel?
    @State private var openCreatedGroup = false

    var body: some View {
        VStack(spacing: 12) {
            searchBar
            content
        }
        .onAppear {
            viewModel.startListening()
            BlockList.shared.start()
        }
        .onDisappear { viewModel.stopListening() }
        .sheet(isPresented: $showCreateGroup, onDismiss: {
            // After the sheet closes, open the group that was just created
            if createdGroup != nil { openCreatedGroup = true }
        }) {
            CreateGroupView { group in
                createdGroup = group
            }
        }
        .navigationDestination(isPresented: $openCreatedGroup) {
            if let createdGroup {
                DirectMessageView(chat: createdGroup)
            }
        }
    }

    // MARK: - Search

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.svPurple.opacity(0.72))
            TextField("Search chats", text: $viewModel.searchText)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(Color.svPurple)
                .tint(Color.svPurple)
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
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.svPurple.opacity(0.14), lineWidth: 1)
                }
        }
        .shadow(color: Color.svPurple.opacity(0.045), radius: 5, x: 0, y: 2)
        .padding(.horizontal)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView("Loading chats…")
                .frame(maxHeight: .infinity)
        } else if viewModel.chats.isEmpty {
            emptyState
        } else {
            ScrollView {
                VStack(spacing: 16) {
                    if viewModel.searchText.isEmpty {
                        createGroupCard
                        filterChips
                    }

                    if viewModel.visibleChats.isEmpty {
                        noResults
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(viewModel.visibleChats) { chat in
                                NavigationLink {
                                    DirectMessageView(chat: chat)
                                } label: {
                                    ChatRow(
                                        title: viewModel.title(for: chat),
                                        preview: viewModel.preview(for: chat),
                                        time: chat.lastMessageTime,
                                        unreadCount: viewModel.unreadCount(in: chat),
                                        isGroup: chat.isGroup,
                                        photo: chat.groupPhoto,
                                        avatar: viewModel.avatar(for: chat),
                                        isMuted: viewModel.isMuted(chat),
                                        isLive: chat.isSessionLive
                                    )
                                }
                                .buttonStyle(.plain)
                                Divider()
                                    .padding(.leading, AvatarSize.medium + 12)
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 88)                    // so the last chat scrolls clear of the pet button
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var createGroupCard: some View {
        Button {
            createdGroup = nil
            showCreateGroup = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "person.2")
                    .font(.title3)
                    .frame(width: AvatarSize.medium, height: AvatarSize.medium)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Create Group")
                        .font(.svRowTitle)
                    Text("Start a study group with your classmates.")
                        .font(.svRowSubtitle)
                        .foregroundStyle(Color.svSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
            }
            .foregroundStyle(Color.svPurple)
            .padding(14)
            .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var filterChips: some View {
        HStack(spacing: 8) {
            ForEach(ChatFilter.allCases) { option in
                let isSelected = viewModel.filter == option
                Button(option.rawValue) {
                    viewModel.filter = option
                }
                .font(.svAction)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .foregroundStyle(isSelected ? Color.white : Color.svPurple)
                .background(isSelected ? Color.svPurple : Color.svTeal, in: Capsule())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "bubble.left")
                .font(.title)
                .frame(width: 72, height: 72)
                .background(Color.svTeal, in: Circle())
            Text("No chats yet")
                .font(.title3.bold())
            Text("Start a conversation with your classmates, or create a study group.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.svSecondary)
            NavigationLink {
                NewMessageView()
            } label: {
                Text("Start a Chat")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.svPurple, in: Capsule())
            }
            // Also here, so a tutor (or student) without any chats can make their first group
            Button {
                createdGroup = nil
                showCreateGroup = true
            } label: {
                Text("Create Group")
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.svTeal, in: Capsule())
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .foregroundStyle(Color.svPurple)
        .padding(.horizontal, 32)
    }

    private var noResults: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.title2)
                .frame(width: 64, height: 64)
                .background(Color.svTeal, in: Circle())
            Text(viewModel.searchText.isEmpty
                 ? "No chats here yet"
                 : "No results for “\(viewModel.searchText)”")
                .font(.svSectionTitle)
            Text(viewModel.searchText.isEmpty
                 ? "Chats of this type will show up here."
                 : "Try a different name, or start a new chat with a classmate.")
                .font(.svRowSubtitle)
                .foregroundStyle(Color.svSecondary)
        }
        .foregroundStyle(Color.svPurple)
        .multilineTextAlignment(.center)
        .padding(.top, 40)
    }
}

// MARK: - One row

struct ChatRow: View {
    let title: String
    let preview: String
    let time: Date?
    let unreadCount: Int
    let isGroup: Bool
    var photo: String? = nil
    var avatar: AvatarConfig? = nil
    var isMuted = false         // bell with a line, and a grey badge instead of purple
    var isLive = false          // a study session is on

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(name: title, isGroup: isGroup, size: AvatarSize.medium, photo: photo, avatar: avatar)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.svRowTitle)
                        .lineLimit(1)
                    if isLive {
                        Text("Live")
                            .font(.svBadge)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AppTheme.success, in: Capsule())
                            .accessibilityLabel("Study session live")
                    }
                    if isMuted {
                        Image(systemName: "bell.slash.fill")
                            .font(.svMeta)
                            .foregroundStyle(Color.svSecondary)
                            .accessibilityLabel("Muted")
                    }
                    Spacer()
                    if let time {
                        Text(Self.shortTime(time))
                            .font(Font.svMeta.weight(unreadCount > 0 && !isMuted ? .bold : .regular))
                    }
                }
                HStack {
                    Text(preview)
                        .font(.svRowSubtitle)
                        .foregroundStyle(Color.svSecondary)
                        .lineLimit(1)
                    Spacer()
                    if unreadCount > 0 {
                        Text("\(unreadCount)")
                            .font(.svBadge)
                            .foregroundStyle(.white)
                            .frame(minWidth: 20, minHeight: 20)
                            .padding(.horizontal, 2)
                            .background(isMuted ? Color.svSecondary : Color.svPurple, in: Capsule())
                            .accessibilityLabel("\(unreadCount) unread")
                    }
                }
            }
        }
        .foregroundStyle(Color.svPurple)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    /// "10:42" today, "Yesterday", "Tue" this week, otherwise "23 Nov".
    static func shortTime(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        if calendar.isDateInYesterday(date) {
            return "Yesterday"
        }
        if let days = calendar.dateComponents([.day], from: date, to: .now).day, days < 7 {
            return date.formatted(.dateTime.weekday(.abbreviated))
        }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }
}

/// Placeholder for screens that aren't built yet.
struct ChatComingSoonView: View {
    let title: String

    var body: some View {
        ContentUnavailableView(title, systemImage: "hammer", description: Text("Coming soon."))
            .navigationTitle(title)
    }
}

#Preview {
    VStack(spacing: 0) {
        ChatRow(title: "IT8108 – Section 2", preview: "@Dr.Haetham: Yes. Focus on the examples", time: .now, unreadCount: 3, isGroup: true)
        Divider()
        ChatRow(title: "@noori", preview: "Can we review chapter 4 together?", time: .now, unreadCount: 2, isGroup: false)
        Divider()
        ChatRow(title: "@fatima.ali", preview: "Thanks! That PDF really helped.", time: .now.addingTimeInterval(-90_000), unreadCount: 0, isGroup: false)
    }
    .padding()
}
