import Foundation
import Observation
import FirebaseFirestore

/// The All / Groups / Direct chips above the chats list.
enum ChatFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case groups = "Groups"
    case direct = "Direct"

    var id: Self { self }
}

@MainActor
@Observable
final class ChatsListViewModel {
    var chats: [ChatModel] = []
    var users: [String: ChatUser] = [:]     // userId → user (names, usernames)
    var searchText = ""
    var filter: ChatFilter = .all
    var isLoading = true

    let currentUserId: String
    @ObservationIgnored private var listener: ListenerRegistration?

    init(currentUserId: String) {
        self.currentUserId = currentUserId
    }

    // MARK: - Listening

    func startListening() {
        guard listener == nil else { return }
        listener = ChatService.shared.listenToChats(for: currentUserId) { [weak self] chats in
            guard let self else { return }
            self.chats = chats
            self.isLoading = false
            Task { await self.loadMissingUsers() }
        }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    // MARK: - What the view shows

    /// Chats after applying the filter chip and the search text.
    var visibleChats: [ChatModel] {
        chats
            .filter { chat in
                switch filter {
                case .all: return true
                case .groups: return chat.isGroup
                case .direct: return !chat.isGroup
                }
            }
            .filter { chat in
                searchText.isEmpty || title(for: chat).localizedCaseInsensitiveContains(searchText)
            }
            .filter { chat in
                // Your 1-to-1 chats with people you blocked are hidden
                guard !chat.isGroup, let otherId = otherParticipant(in: chat) else { return true }
                return !BlockList.shared.isBlocked(otherId)
            }
    }

    /// Group name for groups, "@username" of the other person for 1-to-1 chats.
    func title(for chat: ChatModel) -> String {
        if chat.isGroup {
            return chat.groupName ?? "Group chat"
        }
        guard let otherId = otherParticipant(in: chat) else { return "Chat" }
        return users[otherId]?.handle ?? "Loading…"
    }

    /// The other person's avatar in a 1-to-1 chat (nil for groups).
    func avatar(for chat: ChatModel) -> AvatarConfig? {
        guard !chat.isGroup, let otherId = otherParticipant(in: chat) else { return nil }
        return users[otherId]?.avatar
    }

    /// The grey line under the title: "You: …", "@dana: …" (groups) or just the message.
    func preview(for chat: ChatModel) -> String {
        let text = chat.lastMessage
        guard !text.isEmpty else { return "No messages yet" }
        guard let senderId = chat.lastSenderId else { return text }
        if senderId == currentUserId { return "You: \(text)" }
        if chat.isGroup, let sender = users[senderId] { return "\(sender.handle): \(text)" }
        return text
    }

    func otherParticipant(in chat: ChatModel) -> String? {
        chat.participants.first { $0 != currentUserId }
    }

    func unreadCount(in chat: ChatModel) -> Int {
        chat.unreadCounts[currentUserId] ?? 0
    }

    func isMuted(_ chat: ChatModel) -> Bool {
        chat.isMuted(by: currentUserId)
    }

    /// Muted chats don't count.
    var totalUnread: Int {
        chats.filter { !isMuted($0) }.reduce(0) { $0 + unreadCount(in: $1) }
    }

    // MARK: - Users

    private func loadMissingUsers() async {
        let missing = Set(chats.flatMap(\.participants))
            .subtracting([currentUserId])
            .subtracting(users.keys)

        for id in missing {
            if let user = await ChatService.shared.fetchUser(id: id) {
                users[id] = user
            }
        }
    }
}
