import Foundation
import FirebaseFirestore

/// Every Firestore read and write for the chat feature lives here.
@MainActor
final class ChatService {
    static let shared = ChatService()

    private let db = Firestore.firestore()
    private var userCache: [String: ChatUser] = [:]   // each user is loaded once
    private init() {}

    private var chatsCollection: CollectionReference {
        db.collection("chats")
    }

    private func messagesCollection(in chatId: String) -> CollectionReference {
        chatsCollection.document(chatId).collection("messages")
    }

    // MARK: - Chats list (real-time)

    func listenToChats(for userId: String,
                       onChange: @escaping ([ChatModel]) -> Void) -> ListenerRegistration {
        chatsCollection
            .whereField("participants", arrayContains: userId)
            .addSnapshotListener { snapshot, error in
                if let error {
                    print("❌ Chats listener error:", error.localizedDescription)
                    return
                }
                let chats: [ChatModel] = snapshot?.documents.compactMap { document in
                    do {
                        return try document.data(as: ChatModel.self, with: .estimate)
                    } catch {
                        print("❌ Couldn't read chat \(document.documentID):", error)
                        return nil
                    }
                } ?? []

                // Newest conversation first (sorted here so no Firestore index is needed)
                let sorted = chats.sorted {
                    ($0.lastMessageTime ?? .distantPast) > ($1.lastMessageTime ?? .distantPast)
                }
                onChange(sorted)
            }
    }

    // MARK: - Messages in one chat (real-time)

    func listenToMessages(in chatId: String,
                          onChange: @escaping ([MessageModel]) -> Void) -> ListenerRegistration {
        messagesCollection(in: chatId)
            .order(by: "timestamp")
            .addSnapshotListener { snapshot, error in
                if let error {
                    print("❌ Messages listener error:", error.localizedDescription)
                    return
                }
                let messages: [MessageModel] = snapshot?.documents.compactMap { document in
                    do {
                        return try document.data(as: MessageModel.self, with: .estimate)
                    } catch {
                        print("❌ Couldn't read message \(document.documentID):", error)
                        return nil
                    }
                } ?? []
                onChange(messages)
            }
    }

    // MARK: - Sending

    /// Saves the message AND updates the chat preview + unread counts in one batch.
    func sendMessage(_ text: String,
                     attachment: ChatAttachment? = nil,
                     sharedQuiz: SharedQuiz? = nil,
                     sessionId: String? = nil,
                     isQuestion: Bool = false,
                     from senderId: String,
                     in chat: ChatModel,
                     onError: @escaping (Error) -> Void) {
        guard let chatId = chat.id else { return }

        let batch = db.batch()

        // 1. The new message
        let messageRef = messagesCollection(in: chatId).document()
        var messageData: [String: Any] = [
            "senderId": senderId,
            "text": text,
            "timestamp": FieldValue.serverTimestamp()
        ]
        if let attachment, let encoded = try? Firestore.Encoder().encode(attachment) {
            messageData["attachment"] = encoded
        }
        if let sharedQuiz {
            do {
                messageData["sharedQuiz"] = try Firestore.Encoder().encode(sharedQuiz)
            } catch {
                onError(error)      // never send an empty message instead of the quiz
                return
            }
        }
        if let sessionId { messageData["sessionId"] = sessionId }
        if isQuestion {
            messageData["isQuestion"] = true
            messageData["answered"] = false
        }
        batch.setData(messageData, forDocument: messageRef)

        // 2. Chat preview + 1 unread for everyone except the sender
        //    ("📷 Photo", "📄 notes.pdf", or "📷 caption" when there's text too)
        let preview: String
        if let attachment {
            preview = text.isEmpty ? attachment.previewText : "\(attachment.icon) \(text)"
        } else if let sharedQuiz {
            preview = text.isEmpty ? sharedQuiz.previewText : "\(SharedQuiz.icon) \(text)"
        } else {
            preview = isQuestion ? "❓ \(text)" : text
        }
        var chatUpdates: [String: Any] = [
            "lastMessage": preview,
            "lastSenderId": senderId,
            "lastMessageTime": FieldValue.serverTimestamp()
        ]
        for userId in chat.participants where userId != senderId {
            chatUpdates["unreadCounts.\(userId)"] = FieldValue.increment(Int64(1))
        }
        batch.updateData(chatUpdates, forDocument: chatsCollection.document(chatId))

        batch.commit { [weak self] error in
            if let error {
                print("❌ Send failed:", error.localizedDescription)
                onError(error)
            } else {
                self?.notifyRecipients(chatId: chatId, senderId: senderId,
                                       documentId: self?.notificationId(for: chatId) ?? "chat-\(chatId)") { chat, sender in
                    chat.isGroup ? (chat.groupName ?? "Group chat", "\(sender): \(preview)") : (sender, preview)
                }
            }
        }
    }

    // MARK: - Notifications (shown in Fatima's notification screens)

    /// The notification for a chat has a fixed id, so each chat keeps ONE notification
    /// that shows its newest message, instead of one per message.
    private func notificationId(for chatId: String) -> String { "chat-\(chatId)" }

    /// A notification for everyone else in the chat, except people who muted the chat
    /// or blocked the sender. `text` makes the title and body from the chat and the
    /// sender's @handle. Path: users/{uid}/notifications/{documentId} (kind "chat",
    /// like Fatima's model). Best effort: if it fails, the message itself is still sent.
    private func notifyRecipients(chatId: String, senderId: String, documentId: String,
                                  text: @escaping (ChatModel, String) -> (String, String)) {
        Task {
            do {
                // Read the chat again, so members and mutes are up to date
                let chat = try await chatsCollection.document(chatId).getDocument(as: ChatModel.self)
                var recipients: [String] = []
                for uid in chat.participants where uid != senderId && !chat.isMuted(by: uid) {
                    if await !hasBlocked(uid, senderId) { recipients.append(uid) }
                }
                guard !recipients.isEmpty else { return }

                let sender = await fetchUser(id: senderId)?.handle ?? "Someone"
                let (title, body) = text(chat, sender)

                let batch = db.batch()
                for uid in recipients {
                    let ref = db.collection("users").document(uid)
                        .collection("notifications").document(documentId)
                    batch.setData([
                        "kind": AppNotificationKind.chat.rawValue,
                        "title": title,
                        "body": body,
                        "createdAt": Timestamp(date: .now),
                        "isRead": false,
                        "chatId": chatId
                    ], forDocument: ref)
                }
                try await batch.commit()
            } catch {
                print("⚠️ Chat notification not sent:", error.localizedDescription)
            }
        }
    }

    /// True if `uid` blocked `senderId` (users/{uid}/blocked/{senderId}). Unknown counts as no.
    private func hasBlocked(_ uid: String, _ senderId: String) async -> Bool {
        let document = try? await db.collection("users").document(uid)
            .collection("blocked").document(senderId).getDocument()
        return document?.exists ?? false
    }

    // MARK: - One chat (real-time), for the study session bar

    func listenToChat(_ chatId: String, onChange: @escaping (ChatModel) -> Void) -> ListenerRegistration {
        chatsCollection.document(chatId).addSnapshotListener { snapshot, error in
            if let error {
                print("❌ Chat listener error:", error.localizedDescription)
                return
            }
            if let chat = try? snapshot?.data(as: ChatModel.self, with: .estimate) { onChange(chat) }
        }
    }

    // MARK: - Study sessions (StudySession.swift)

    /// Starts a session: saves it on the chat, adds a "started" line, and notifies
    /// every member who hasn't muted the group. `opensToEveryone` also turns off
    /// "Only tutors can post", so students can ask questions.
    func startStudySession(topic: String, in chat: ChatModel, by userId: String, handle: String,
                           opensToEveryone: Bool = false) async throws -> StudySession? {
        guard let chatId = chat.id else { return nil }
        let session = StudySession(id: UUID().uuidString, topic: topic, startedBy: userId, startedAt: .now)
        let line = topic.isEmpty ? "\(handle) started a study session"
                                 : "\(handle) started a study session: \(topic)"

        let encodedSession = try Firestore.Encoder().encode(session)
        let batch = db.batch()
        batch.setData([
            "senderId": userId,
            "text": line,
            "kind": ChatEventKind.sessionStarted.rawValue,
            "sessionId": session.id,
            "timestamp": FieldValue.serverTimestamp()
        ], forDocument: messagesCollection(in: chatId).document())
        var updates: [String: Any] = [
            "studySession": encodedSession,
            "lastMessage": "🟢 Study session started",
            "lastSenderId": userId,
            "lastMessageTime": FieldValue.serverTimestamp()
        ]
        for id in chat.participants where id != userId {
            updates["unreadCounts.\(id)"] = FieldValue.increment(Int64(1))
        }
        if opensToEveryone { updates["tutorsOnly"] = false }
        batch.updateData(updates, forDocument: chatsCollection.document(chatId))
        try await batch.commit()

        notifyRecipients(chatId: chatId, senderId: userId, documentId: "session-\(chatId)") { chat, _ in
            let group = chat.groupName ?? "your group"
            let about = topic.isEmpty ? "" : " on \(topic)"
            return ("Study session started", "\(group) is revising\(about) now. Join in and ask your questions!")
        }
        return session
    }

    /// Ends the session: removes it from the chat and adds an "ended" line with the summary.
    /// Does nothing if someone else already ended it, so there's only ever one summary.
    func endStudySession(_ summary: SessionSummary, in chat: ChatModel, by userId: String) async throws {
        guard let chatId = chat.id else { return }
        let encodedSummary = try Firestore.Encoder().encode(summary)
        let sessionId = summary.sessionId
        let eventKind = ChatEventKind.sessionEnded.rawValue
        let chatRef = chatsCollection.document(chatId)
        let messageRef = messagesCollection(in: chatId).document()

        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let live = try transaction.getDocument(chatRef).data()?["studySession"] as? [String: Any]
                guard live?["id"] as? String == sessionId else { return nil }     // already ended
                transaction.setData([
                    "senderId": userId,
                    "text": "Study session ended",
                    "kind": eventKind,
                    "sessionId": sessionId,
                    "summary": encodedSummary,
                    "timestamp": FieldValue.serverTimestamp()
                ], forDocument: messageRef)
                transaction.updateData([
                    "studySession": FieldValue.delete(),
                    "lastMessage": "Study session ended",
                    "lastSenderId": userId,
                    "lastMessageTime": FieldValue.serverTimestamp()
                ], forDocument: chatRef)
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }

    func setAnswered(_ answered: Bool, messageId: String, chatId: String) async throws {
        try await messagesCollection(in: chatId).document(messageId).updateData(["answered": answered])
    }

    /// Saves the AI summary on the "session ended" line.
    func saveAISummary(_ sections: [SummarySection], messageId: String, chatId: String) async throws {
        let encoder = Firestore.Encoder()
        let encoded = try sections.map { try encoder.encode($0) }
        try await messagesCollection(in: chatId).document(messageId).updateData(["summary.aiSummary": encoded])
    }

    // MARK: - Unread count

    func markAsRead(chatId: String, userId: String) {
        chatsCollection.document(chatId).updateData([
            "unreadCounts.\(userId)": 0
        ]) { error in
            if let error {
                print("❌ Mark as read failed:", error.localizedDescription)
            }
        }
        // Opening the chat also marks its notifications as read (if there are any)
        let notifications = db.collection("users").document(userId).collection("notifications")
        for id in [notificationId(for: chatId), "session-\(chatId)"] {
            notifications.document(id).updateData(["isRead": true]) { _ in }
        }
    }

    // MARK: - Mute

    /// Mutes or unmutes a chat for one person (nobody else is affected).
    func setMuted(_ muted: Bool, chatId: String, userId: String) async throws {
        try await chatsCollection.document(chatId).updateData([
            "mutedBy": muted ? FieldValue.arrayUnion([userId]) : FieldValue.arrayRemove([userId])
        ])
    }

    // MARK: - Users

    /// Reads a user from users/{userId} (Maira's field names). Cached after the first load.
    func fetchUser(id: String) async -> ChatUser? {
        if let cached = userCache[id] { return cached }
        do {
            let document = try await db.collection("users").document(id).getDocument()
            guard let data = document.data() else { return nil }
            let user = makeUser(id: id, data: data)
            userCache[id] = user
            return user
        } catch {
            print("❌ Couldn't load user \(id):", error.localizedDescription)
            return nil
        }
    }

    /// Every user in the app (for New Message / Create Group).
    func fetchAllUsers() async -> [ChatUser] {
        do {
            let snapshot = try await db.collection("users").getDocuments()
            let users = snapshot.documents.map { makeUser(id: $0.documentID, data: $0.data()) }
            for user in users { userCache[user.id] = user }
            return users
        } catch {
            print("❌ Couldn't load users:", error.localizedDescription)
            return []
        }
    }

    private func makeUser(id: String, data: [String: Any]) -> ChatUser {
        ChatUser(
            id: id,
            fullName: data["fullName"] as? String ?? "",
            username: data["username"] as? String ?? "",
            email: data["email"] as? String ?? "",
            role: data["role"] as? String ?? "",
            avatar: (data["avatar"] as? [String: Any]).flatMap {
                try? Firestore.Decoder().decode(AvatarConfig.self, from: $0)
            },
            status: data["status"] as? String ?? ""
        )
    }

    // MARK: - Groups

    /// Creates a group chat. The creator is the first member and the group admin.
    func createGroup(name: String,
                     createdBy creator: String,
                     members: [String],
                     tutorsOnly: Bool,
                     photo: String? = nil) async throws -> ChatModel {
        let participants = [creator] + members.filter { $0 != creator }
        var unreadCounts: [String: Int] = [:]
        for id in participants { unreadCounts[id] = 0 }

        let newGroup = chatsCollection.document()
        var data: [String: Any] = [
            "participants": participants,
            "isGroup": true,
            "groupName": name,
            "createdBy": creator,
            "admins": [creator],
            "tutorsOnly": tutorsOnly,
            "lastMessage": "",
            "lastMessageTime": FieldValue.serverTimestamp(),
            "unreadCounts": unreadCounts
        ]
        if let photo { data["groupPhoto"] = photo }
        try await newGroup.setData(data)
        return try await newGroup.getDocument(as: ChatModel.self)
    }

    /// Turns "Only tutors can post" on or off.
    func setTutorsOnly(_ tutorsOnly: Bool, chatId: String) async throws {
        try await chatsCollection.document(chatId).updateData(["tutorsOnly": tutorsOnly])
    }

    /// Sets the group photo, or removes it when `photo` is nil.
    func updateGroupPhoto(chatId: String, photo: String?) async throws {
        let value: Any = photo.map { $0 as Any } ?? FieldValue.delete()
        try await chatsCollection.document(chatId).updateData(["groupPhoto": value])
    }

    /// Adds people to an existing group (each starts with 0 unread).
    func addMembers(chatId: String, userIds: [String]) async throws {
        var updates: [String: Any] = ["participants": FieldValue.arrayUnion(userIds)]
        for id in userIds {
            updates["unreadCounts.\(id)"] = 0
        }
        try await chatsCollection.document(chatId).updateData(updates)
    }

    /// Removes someone from a group (members, admins and unread counts).
    /// If no admin is left, the first person in `nextAdmins` who is still a member
    /// becomes the admin, so a group always has someone who can manage it.
    /// `opensToEveryone` turns off "Only tutors can post" (used when the last tutor leaves).
    func leaveGroup(chatId: String, userId: String,
                    nextAdmins: [String] = [], opensToEveryone: Bool = false) async throws {
        let chatRef = chatsCollection.document(chatId)
        // A transaction, so two admins leaving at the same moment can't leave the group without one.
        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let data = try transaction.getDocument(chatRef).data() ?? [:]
                let members = (data["participants"] as? [String] ?? []).filter { $0 != userId }
                var admins = (data["admins"] as? [String] ?? []).filter { members.contains($0) }
                if admins.isEmpty, let next = nextAdmins.first(where: { members.contains($0) }) ?? members.first {
                    admins = [next]
                }
                var updates: [String: Any] = [
                    "participants": members,
                    "admins": admins,
                    "mutedBy": FieldValue.arrayRemove([userId]),
                    "unreadCounts.\(userId)": FieldValue.delete()
                ]
                if opensToEveryone { updates["tutorsOnly"] = false }
                transaction.updateData(updates, forDocument: chatRef)
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }

    /// Deletes a group and all its messages, 400 at a time (a Firestore batch holds
    /// at most 500 writes). The group itself goes last, so if the connection drops
    /// halfway the admin still sees it and can delete it again.
    func deleteGroup(chatId: String) async throws {
        while true {
            let messages = try await messagesCollection(in: chatId)
                .limit(to: 400)
                .getDocuments(source: .server)
            if messages.isEmpty { break }
            let batch = db.batch()
            for message in messages.documents {
                batch.deleteDocument(message.reference)
            }
            try await batch.commit()
        }
        try await chatsCollection.document(chatId).delete()
    }

    /// Groups that both people are in (for Contact Info).
    func sharedGroups(between me: String, and other: String) async -> [ChatModel] {
        do {
            let snapshot = try await chatsCollection
                .whereField("participants", arrayContains: me)
                .getDocuments()
            return snapshot.documents
                .compactMap { try? $0.data(as: ChatModel.self) }
                .filter { $0.isGroup && $0.participants.contains(other) }
                .sorted { ($0.groupName ?? "") < ($1.groupName ?? "") }
        } catch {
            print("❌ Couldn't load shared groups:", error.localizedDescription)
            return []
        }
    }

    // MARK: - Reports (read by Amnah's admin screens)

    func submitReport(kind: ReportKind,
                      targetId: String,
                      targetName: String,
                      reason: String,
                      details: String,
                      chatId: String?,
                      reporterId: String) async throws {
        var data: [String: Any] = [
            "type": kind.firestoreValue,
            "reportedId": targetId,
            "reportedName": targetName,
            "reporterId": reporterId,
            "reason": reason,
            "details": details,
            "status": "open",
            "createdAt": FieldValue.serverTimestamp()
        ]
        if let chatId { data["chatId"] = chatId }
        _ = try await db.collection("reports").addDocument(data: data)
    }

    // MARK: - Starting a 1-to-1 chat

    /// IDs of the people you have 1-to-1 chats with, most recent first.
    func recentDirectContacts(for userId: String) async -> [String] {
        do {
            let snapshot = try await chatsCollection
                .whereField("participants", arrayContains: userId)
                .getDocuments()
            return snapshot.documents
                .compactMap { try? $0.data(as: ChatModel.self) }
                .filter { !$0.isGroup }
                .sorted { ($0.lastMessageTime ?? .distantPast) > ($1.lastMessageTime ?? .distantPast) }
                .compactMap { chat in chat.participants.first { $0 != userId } }
        } catch {
            print("❌ Couldn't load recent contacts:", error.localizedDescription)
            return []
        }
    }

    /// Your existing 1-to-1 chat with this person, or nil if you don't have one yet.
    func directChat(between me: String, and other: String) async throws -> ChatModel? {
        try await chatsCollection
            .whereField("participants", arrayContains: me)
            .getDocuments()
            .documents
            .compactMap { try? $0.data(as: ChatModel.self) }
            .first { !$0.isGroup && $0.participants.contains(other) }
    }

    /// Returns your existing 1-to-1 chat with this person, or creates a new one.
    /// (Checking first stops you ending up with two chats with the same person.)
    func findOrCreateDirectChat(between me: String, and other: String) async throws -> ChatModel {
        if let existing = try await directChat(between: me, and: other) {
            return existing
        }

        let newChat = chatsCollection.document()
        try await newChat.setData([
            "participants": [me, other],
            "isGroup": false,
            "lastMessage": "",
            "lastMessageTime": FieldValue.serverTimestamp(),
            "unreadCounts": [me: 0, other: 0]
        ])
        return try await newChat.getDocument(as: ChatModel.self)
    }
}
