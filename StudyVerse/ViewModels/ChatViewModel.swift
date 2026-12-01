import Foundation
import Observation
import FirebaseFirestore

/// Holds the messages of ONE conversation and sends new ones.
@MainActor
@Observable
final class ChatViewModel {
    let chat: ChatModel
    let currentUserId: String

    var messages: [MessageModel] = []
    var users: [String: ChatUser] = [:]     // everyone in the chat
    var newMessageText = ""
    var errorMessage: String?

    @ObservationIgnored private var listener: ListenerRegistration?

    init(chat: ChatModel, currentUserId: String) {
        self.chat = chat
        self.currentUserId = currentUserId
    }

    // MARK: - Real-time messages

    func startListening() {
        guard listener == nil, let chatId = chat.id else { return }

        ChatService.shared.markAsRead(chatId: chatId, userId: currentUserId)

        listener = ChatService.shared.listenToMessages(in: chatId) { [weak self] messages in
            guard let self else { return }
            self.messages = messages

            // New message from someone else while the chat is open → keep unread at 0
            if let last = messages.last, last.senderId != self.currentUserId {
                ChatService.shared.markAsRead(chatId: chatId, userId: self.currentUserId)
            }
        }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    // MARK: - People in the chat

    func loadUsers() async {
        for id in chat.participants where users[id] == nil {
            if let user = await ChatService.shared.fetchUser(id: id) {
                users[id] = user
            }
        }
    }

    var otherUserId: String? {
        chat.participants.first { $0 != currentUserId }
    }

    /// Header title: group name, or the other person's @username.
    var title: String {
        if chat.isGroup { return chat.groupName ?? "Group chat" }
        guard let otherUserId, let user = users[otherUserId] else { return "Chat" }
        return user.handle
    }

    /// Small line under the title: "8 members", or the other person's role.
    var subtitle: String {
        if chat.isGroup { return "\(chat.participants.count) members" }
        guard let otherUserId, let user = users[otherUserId] else { return "" }
        return user.role.capitalized
    }

    func handle(for senderId: String) -> String {
        users[senderId]?.handle ?? "…"
    }

    func isTutor(_ senderId: String) -> Bool {
        users[senderId]?.isTutor ?? false
    }

    // MARK: - Sending

    private var trimmedText: String {
        newMessageText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canSend: Bool {
        !trimmedText.isEmpty
    }

    func send() {
        let text = trimmedText
        guard !text.isEmpty else { return }

        newMessageText = ""
        errorMessage = nil

        ChatService.shared.sendMessage(text, from: currentUserId, in: chat) { [weak self] _ in
            self?.errorMessage = "Your message wasn't sent. Check your connection and try again."
            self?.newMessageText = text
        }
    }

    func isMine(_ message: MessageModel) -> Bool {
        message.senderId == currentUserId
    }
}
