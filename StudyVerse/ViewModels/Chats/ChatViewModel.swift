import Foundation
import Observation
import FirebaseFirestore
import PhotosUI
import SwiftUI
import UIKit

/// Holds the messages of ONE conversation and sends new ones.
@MainActor
@Observable
final class ChatViewModel {
    private(set) var chat: ChatModel      // updated locally when members are removed
    let currentUserId: String

    var messages: [MessageModel] = []
    var users: [String: ChatUser] = [:]     // everyone in the chat
    var newMessageText = ""
    var errorMessage: String?

    // Attachments (photo, camera, PDF)
    var pendingAttachment: PendingAttachment?
    var pendingQuiz: SharedQuiz?            // picked in "Share a quiz", not sent yet
    var isPreparingAttachment = false
    var isSending = false

    /// Message picked in Group Info → Search: the conversation scrolls to it.
    var focusedMessageId: String?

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
        if chat.isGroup {
            return "\(chat.memberCount) members" + (chat.isTutorsOnly ? " · Tutors only" : "")
        }
        guard let otherUserId, let user = users[otherUserId] else { return "" }
        return user.role.capitalized
    }

    /// False in tutors-only groups when you're a student.
    var canPost: Bool {
        guard chat.isTutorsOnly else { return true }
        return users[currentUserId]?.isTutor ?? false
    }

    /// "You created the group" / "@dana created the group"
    var createdGroupText: String? {
        guard chat.isGroup, let creator = chat.createdBy else { return nil }
        let who = creator == currentUserId ? "You" : handle(for: creator)
        return "\(who) created the group"
    }

    var isCurrentUserAdmin: Bool {
        chat.isAdmin(currentUserId)
    }

    /// Members in the order the design shows them: tutors, admins, you, then everyone else.
    var sortedMemberIds: [String] {
        func rank(_ id: String) -> Int {
            if isTutor(id) { return 0 }
            if chat.isAdmin(id) { return 1 }
            if id == currentUserId { return 2 }
            return 3
        }
        return chat.participants.enumerated()
            .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }
            .map(\.element)
    }

    func leaveGroup() async -> Bool {
        guard let chatId = chat.id else { return false }
        do {
            try await ChatService.shared.leaveGroup(chatId: chatId, userId: currentUserId)
            return true
        } catch {
            print("❌ Couldn't leave group:", error.localizedDescription)
            return false
        }
    }

    /// Admins only: adds people to the group.
    func addMembers(_ ids: [String]) async -> Bool {
        guard let chatId = chat.id, !ids.isEmpty else { return false }
        do {
            try await ChatService.shared.addMembers(chatId: chatId, userIds: ids)
            for id in ids where !chat.participants.contains(id) {
                chat.participants.append(id)
            }
            await loadUsers()
            return true
        } catch {
            print("❌ Couldn't add members:", error.localizedDescription)
            return false
        }
    }

    /// Admins only: takes someone out of the group.
    func removeMember(_ userId: String) async -> Bool {
        guard let chatId = chat.id else { return false }
        do {
            try await ChatService.shared.leaveGroup(chatId: chatId, userId: userId)
            chat.participants.removeAll { $0 == userId }
            chat.admins?.removeAll { $0 == userId }
            return true
        } catch {
            print("❌ Couldn't remove member:", error.localizedDescription)
            return false
        }
    }

    /// Admins: sets or removes the group photo.
    func updateGroupPhoto(_ photo: String?) async throws {
        guard let chatId = chat.id else { return }
        try await ChatService.shared.updateGroupPhoto(chatId: chatId, photo: photo)
        chat.groupPhoto = photo
    }

    // MARK: - Mute

    var isMuted: Bool { chat.isMuted(by: currentUserId) }

    /// Changes the tile straight away, and puts it back if saving fails.
    func toggleMute() async -> Bool {
        guard let chatId = chat.id else { return false }
        let previous = chat.mutedBy
        let mute = !isMuted
        chat.mutedBy = (previous ?? []).filter { $0 != currentUserId } + (mute ? [currentUserId] : [])
        do {
            try await ChatService.shared.setMuted(mute, chatId: chatId, userId: currentUserId)
            return true
        } catch {
            print("❌ Couldn't change mute:", error.localizedDescription)
            chat.mutedBy = previous
            return false
        }
    }

    // MARK: - Search

    /// Messages whose text, PDF name or quiz title contains the search, newest first.
    /// Messages from people you blocked are left out.
    func searchMessages(_ query: String) -> [MessageModel] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return messages.reversed().filter { message in
            !BlockList.shared.isBlocked(message.senderId)
                && message.searchableText.localizedStandardContains(query)
        }
    }

    /// Opens (or creates) your 1-to-1 chat with a group member.
    func openDirectChat(with userId: String) async -> ChatModel? {
        do {
            return try await ChatService.shared.findOrCreateDirectChat(between: currentUserId, and: userId)
        } catch {
            print("❌ Couldn't open chat:", error.localizedDescription)
            return nil
        }
    }

    func deleteGroup() async -> Bool {
        guard let chatId = chat.id else { return false }
        do {
            try await ChatService.shared.deleteGroup(chatId: chatId)
            return true
        } catch {
            print("❌ Couldn't delete group:", error.localizedDescription)
            return false
        }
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
        (!trimmedText.isEmpty || pendingAttachment != nil || pendingQuiz != nil) && !isPreparingAttachment && !isSending
    }

    func send() {
        let text = trimmedText
        guard canSend else { return }

        if let pending = pendingAttachment {
            sendWithAttachment(pending, caption: text)
            return
        }

        let quiz = pendingQuiz
        pendingQuiz = nil

        newMessageText = ""
        errorMessage = nil

        ChatService.shared.sendMessage(text, sharedQuiz: quiz, from: currentUserId, in: chat) { [weak self] _ in
            self?.errorMessage = "Your \(quiz == nil ? "message" : "quiz") wasn't sent. Check your connection and try again."
            self?.newMessageText = text
            self?.pendingQuiz = quiz
        }
    }

    // MARK: - Attachments

    private func sendWithAttachment(_ pending: PendingAttachment, caption: String) {
        guard let chatId = chat.id else { return }
        isSending = true
        errorMessage = nil
        Task {
            defer { isSending = false }
            do {
                let attachment = try await ChatAttachments.store.store(pending, chatId: chatId)
                pendingAttachment = nil
                newMessageText = ""
                ChatService.shared.sendMessage(caption, attachment: attachment, from: currentUserId, in: chat) { [weak self] _ in
                    self?.errorMessage = "Your attachment wasn't sent. Check your connection and try again."
                    self?.pendingAttachment = pending
                    self?.newMessageText = caption
                }
            } catch {
                errorMessage = "Your attachment wasn't sent. Check your connection and try again."
            }
        }
    }

    func attachPhoto(_ item: PhotosPickerItem) async {
        await prepare {
            guard let data = try await item.loadTransferable(type: Data.self) else { throw ChatAttachmentError.unreadable }
            return try await ChatAttachments.photo(from: data)
        }
    }

    func attachCameraPhoto(_ image: UIImage) async {
        await prepare {
            guard let data = image.jpegData(compressionQuality: 0.9) else { throw ChatAttachmentError.unreadable }
            return try await ChatAttachments.photo(from: data)
        }
    }

    func attachDocument(_ result: Result<URL, Error>) async {
        await prepare {
            try ChatAttachments.document(at: result.get())
        }
    }

    func removeAttachment() {
        pendingAttachment = nil
    }

    /// A message holds one thing at a time: a quiz replaces a picked photo or PDF.
    func attachQuiz(_ quiz: SharedQuiz) {
        pendingAttachment = nil
        pendingQuiz = quiz
        errorMessage = nil
    }

    private func prepare(_ make: () async throws -> PendingAttachment) async {
        isPreparingAttachment = true
        defer { isPreparingAttachment = false }
        do {
            pendingAttachment = try await make()
            pendingQuiz = nil
            errorMessage = nil
        } catch let error as ChatAttachmentError {
            errorMessage = error.errorDescription
        } catch let error as ProofFileError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = ChatAttachmentError.unreadable.errorDescription
        }
    }

    func isMine(_ message: MessageModel) -> Bool {
        message.senderId == currentUserId
    }
}
