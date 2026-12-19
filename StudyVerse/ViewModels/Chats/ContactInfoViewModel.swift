import Foundation
import Observation

/// Data for Contact Info: the person, and the groups you're both in. (Task: 24 Nov)
@MainActor
@Observable
final class ContactInfoViewModel {
    let userId: String
    let currentUserId: String

    var user: ChatUser?
    var sharedGroups: [ChatModel] = []
    var directChat: ChatModel?      // your 1-to-1 chat, nil until you've started one
    var isLoading = true
    var isOpening = false
    var errorMessage: String?

    init(userId: String, currentUserId: String) {
        self.userId = userId
        self.currentUserId = currentUserId
    }

    func load() async {
        user = await ChatService.shared.fetchUser(id: userId)
        sharedGroups = await ChatService.shared.sharedGroups(between: currentUserId, and: userId)
        directChat = try? await ChatService.shared.directChat(between: currentUserId, and: userId)
        isLoading = false
    }

    // MARK: - Mute

    var isMuted: Bool { directChat?.isMuted(by: currentUserId) ?? false }

    /// Changes the tile straight away, and puts it back if saving fails.
    func toggleMute() async {
        guard let chatId = directChat?.id else { return }
        let previous = directChat?.mutedBy
        let mute = !isMuted
        directChat?.mutedBy = (previous ?? []).filter { $0 != currentUserId } + (mute ? [currentUserId] : [])
        do {
            try await ChatService.shared.setMuted(mute, chatId: chatId, userId: currentUserId)
        } catch {
            print("❌ Couldn't change mute:", error.localizedDescription)
            directChat?.mutedBy = previous
            errorMessage = "Couldn't \(mute ? "mute" : "unmute") this chat. Check your connection and try again."
        }
    }

    /// Opens (or creates) your 1-to-1 chat with this person.
    func openDirectChat() async -> ChatModel? {
        isOpening = true
        defer { isOpening = false }
        do {
            return try await ChatService.shared.findOrCreateDirectChat(between: currentUserId, and: userId)
        } catch {
            print("❌ Couldn't open chat:", error.localizedDescription)
            errorMessage = "Couldn't open the chat. Check your connection and try again."
            return nil
        }
    }
}
