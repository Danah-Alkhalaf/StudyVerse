import Foundation
import Observation

/// Data for the New Message screen: who you can start a chat with.
@MainActor
@Observable
final class NewMessageViewModel {
    let currentUserId: String

    var suggested: [ChatUser] = []      // people you chatted with recently (max 3)
    var everyone: [ChatUser] = []       // all other students
    var searchText = ""
    var isLoading = true
    var isOpening = false
    var errorMessage: String?

    init(currentUserId: String) {
        self.currentUserId = currentUserId
    }

    func load() async {
        let students = await ChatService.shared.fetchAllUsers()
            .filter { $0.id != currentUserId && !$0.isTutor }   // students only, not yourself
            .sorted { $0.handle.localizedCaseInsensitiveCompare($1.handle) == .orderedAscending }

        let recentIds = await ChatService.shared.recentDirectContacts(for: currentUserId)
        suggested = Array(recentIds.compactMap { id in students.first { $0.id == id } }.prefix(3))
        everyone = students.filter { student in !suggested.contains { $0.id == student.id } }
        isLoading = false
    }

    // MARK: - Search

    var visibleSuggested: [ChatUser] { suggested.filter(matchesSearch) }
    var visibleEveryone: [ChatUser] { everyone.filter(matchesSearch) }

    private func matchesSearch(_ user: ChatUser) -> Bool {
        guard !BlockList.shared.isBlocked(user.id) else { return false }   // blocked people are hidden
        return searchText.isEmpty
            || user.handle.localizedCaseInsensitiveContains(searchText)
            || user.fullName.localizedCaseInsensitiveContains(searchText)
    }

    // MARK: - Opening a chat

    /// Finds or creates the 1-to-1 chat with this student.
    func openChat(with user: ChatUser) async -> ChatModel? {
        isOpening = true
        defer { isOpening = false }
        do {
            return try await ChatService.shared.findOrCreateDirectChat(between: currentUserId, and: user.id)
        } catch {
            print("❌ Couldn't open chat:", error.localizedDescription)
            errorMessage = "Couldn't open the chat. Check your connection and try again."
            return nil
        }
    }
}
