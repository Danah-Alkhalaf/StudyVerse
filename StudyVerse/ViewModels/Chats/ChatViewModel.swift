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

    /// Study sessions: the next message is sent as a ❓ question.
    var isAskingQuestion = false

    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private var chatListener: ListenerRegistration?

    init(chat: ChatModel, currentUserId: String) {
        self.chat = chat
        self.currentUserId = currentUserId
    }

    // MARK: - Real-time messages

    func startListening() {
        guard listener == nil, let chatId = chat.id else { return }

        ChatService.shared.markAsRead(chatId: chatId, userId: currentUserId)

        // The chat itself, so a study session starting or ending shows for everyone at once
        chatListener = ChatService.shared.listenToChat(chatId) { [weak self] updated in
            guard let self else { return }
            self.chat = updated
            if updated.studySession == nil { self.isAskingQuestion = false }
        }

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
        chatListener?.remove()
        chatListener = nil
    }

    // MARK: - Study sessions (StudySession.swift)

    var session: StudySession? { chat.studySession }

    /// Group admins and tutors can start and end sessions.
    var canManageSession: Bool {
        chat.isGroup && (isCurrentUserAdmin || isTutor(currentUserId))
    }

    // MARK: - "Only tutors can post"

    /// Every tutor in the group gets this toggle, also one a student added.
    var canChangeTutorsOnly: Bool { chat.isGroup && isTutor(currentUserId) }

    /// A tutor starting a session opens the group, so students can ask questions.
    var opensWhenSessionStarts: Bool { chat.isTutorsOnly && isTutor(currentUserId) }

    /// Changes the toggle straight away, and puts it back if saving fails.
    func setTutorsOnly(_ tutorsOnly: Bool) async -> Bool {
        guard let chatId = chat.id, canChangeTutorsOnly else { return false }
        let previous = chat.tutorsOnly
        chat.tutorsOnly = tutorsOnly
        do {
            try await ChatService.shared.setTutorsOnly(tutorsOnly, chatId: chatId)
            return true
        } catch {
            print("❌ Couldn't change who can post:", error.localizedDescription)
            chat.tutorsOnly = previous
            return false
        }
    }

    /// Messages people typed during a session (not the started / ended lines).
    func messages(inSession sessionId: String) -> [MessageModel] {
        messages.filter { $0.sessionId == sessionId && !$0.isEvent }
    }

    /// Questions in the live session, newest first.
    var sessionQuestions: [MessageModel] {
        guard let session else { return [] }
        return Array(messages(inSession: session.id).filter { $0.isQuestion ?? false }.reversed())
    }

    var openQuestionCount: Int { sessionQuestions.filter(\.isOpenQuestion).count }

    func startSession(topic: String) async -> Bool {
        let cleanTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let opens = opensWhenSessionStarts
            let started = try await ChatService.shared.startStudySession(
                topic: cleanTopic, in: chat, by: currentUserId,
                handle: users[currentUserId]?.handle ?? "Someone", opensToEveryone: opens)
            chat.studySession = started         // shows straight away in Group Info
            if opens { chat.tutorsOnly = false }
            return true
        } catch {
            print("❌ Couldn't start study session:", error.localizedDescription)
            return false
        }
    }

    func endSession() async -> Bool {
        guard let session else { return false }
        let typed = messages(inSession: session.id)
        let questions = typed.filter { $0.isQuestion ?? false }
        let summary = SessionSummary(
            sessionId: session.id,
            topic: session.topic,
            minutes: max(1, Int(Date.now.timeIntervalSince(session.startedAt) / 60)),
            messageCount: typed.count,
            questionCount: questions.count,
            unansweredQuestions: questions.filter(\.isOpenQuestion).prefix(5).map(\.text))
        do {
            try await ChatService.shared.endStudySession(summary, in: chat, by: currentUserId)
            chat.studySession = nil
            return true
        } catch {
            print("❌ Couldn't end study session:", error.localizedDescription)
            return false
        }
    }

    /// The person who asked, group admins and tutors can mark a question answered.
    func canMarkAnswered(_ message: MessageModel) -> Bool {
        isMine(message) || canManageSession
    }

    func toggleAnswered(_ message: MessageModel) async {
        guard let chatId = chat.id, let id = message.id else { return }
        do {
            try await ChatService.shared.setAnswered(!(message.answered ?? false), messageId: id, chatId: chatId)
        } catch {
            errorMessage = "Couldn't update the question. Check your connection and try again."
        }
    }

    /// Makes an AI summary of a finished session with Dana's AIService and saves it
    /// on the "session ended" line. Returns an error message, or nil on success.
    func createAISummary(for endMessage: MessageModel) async -> String? {
        guard let chatId = chat.id, let id = endMessage.id, let summary = endMessage.summary else { return nil }
        let transcript = messages(inSession: summary.sessionId)
            .filter { !$0.text.isEmpty && !BlockList.shared.isBlocked($0.senderId) }
            .map { "\(handle(for: $0.senderId))\(($0.isQuestion ?? false) ? " (question)" : ""): \($0.text)" }
            .joined(separator: "\n")
        let title = summary.topic.isEmpty ? "Group study session" : "Study session: \(summary.topic)"
        do {
            let sections = try await AIService.shared.generateSummary(from: transcript, title: title)
            try await ChatService.shared.saveAISummary(sections, messageId: id, chatId: chatId)
            return nil
        } catch AIServiceError.notEnoughText {
            return "There isn't enough discussion in this session to summarise yet."
        } catch let error as AIServiceError {
            return error.errorDescription
        } catch {
            return "Couldn't save the summary. Check your connection and try again."
        }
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

    /// Who becomes the group admin if you leave, or nil if another admin stays
    /// (or nobody is left). Tutors first, then whoever joined first.
    var nextAdminId: String? {
        let otherAdmins = (chat.admins ?? []).filter { $0 != currentUserId }
        guard isCurrentUserAdmin, otherAdmins.isEmpty else { return nil }
        return sortedMemberIds.first { $0 != currentUserId }
    }

    /// True if you're the last tutor in an "Only tutors can post" group:
    /// once you leave, nobody could write in it anymore.
    var isLastTutorInTutorsOnlyGroup: Bool { locksGroupIfLeaving(currentUserId) }

    private func locksGroupIfLeaving(_ userId: String) -> Bool {
        guard chat.isTutorsOnly, isTutor(userId) else { return false }
        let others = chat.participants.filter { $0 != userId }
        // Someone who hasn't loaded yet might be a tutor, so then nothing changes.
        return others.allSatisfy { users[$0] != nil && !isTutor($0) }
    }

    func leaveGroup() async -> Bool {
        guard let chatId = chat.id else { return false }
        do {
            try await ChatService.shared.leaveGroup(chatId: chatId, userId: currentUserId,
                                                    nextAdmins: sortedMemberIds,
                                                    opensToEveryone: isLastTutorInTutorsOnlyGroup)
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
            let opens = locksGroupIfLeaving(userId)
            try await ChatService.shared.leaveGroup(chatId: chatId, userId: userId, opensToEveryone: opens)
            if opens { chat.tutorsOnly = false }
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
        let asQuestion = isAskingQuestion && session != nil && quiz == nil
        isAskingQuestion = false

        newMessageText = ""
        errorMessage = nil

        ChatService.shared.sendMessage(text, sharedQuiz: quiz, sessionId: session?.id, isQuestion: asQuestion,
                                       from: currentUserId, in: chat) { [weak self] _ in
            self?.errorMessage = "Your \(quiz == nil ? (asQuestion ? "question" : "message") : "quiz") wasn't sent. Check your connection and try again."
            self?.newMessageText = text
            self?.pendingQuiz = quiz
            self?.isAskingQuestion = asQuestion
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
                ChatService.shared.sendMessage(caption, attachment: attachment, sessionId: session?.id,
                                               from: currentUserId, in: chat) { [weak self] _ in
                    self?.errorMessage = "Your attachment wasn't sent. Check your connection and try again."
                    self?.pendingAttachment = pending
                    self?.newMessageText = caption
                }
            } catch {
                print("❌ Attachment upload failed:", error.localizedDescription)   // e.g. a wrong Cloudinary preset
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
