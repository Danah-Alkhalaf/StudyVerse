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
        batch.setData(messageData, forDocument: messageRef)

        // 2. Chat preview + 1 unread for everyone except the sender
        //    ("📷 Photo", "📄 notes.pdf", or "📷 caption" when there's text too)
        let preview: String
        if let attachment {
            preview = text.isEmpty ? attachment.previewText : "\(attachment.icon) \(text)"
        } else if let sharedQuiz {
            preview = text.isEmpty ? sharedQuiz.previewText : "\(SharedQuiz.icon) \(text)"
        } else {
            preview = text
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
                self?.notifyRecipients(chatId: chatId, senderId: senderId, preview: preview)
            }
        }
    }

    // MARK: - Notifications (shown in Fatima's notification screens)

    /// The notification for a chat has a fixed id, so each chat keeps ONE notification
    /// that shows its newest message, instead of one per message.
    private func notificationId(for chatId: String) -> String { "chat-\(chatId)" }

    /// After a message is sent: a notification for everyone else in the chat,
    /// except people who muted the chat or blocked the sender.
    /// Path: users/{uid}/notifications/chat-{chatId} (kind "chat", like Fatima's model).
    /// Best effort: if it fails, the message itself is still sent.
    private func notifyRecipients(chatId: String, senderId: String, preview: String) {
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
                let title = chat.isGroup ? (chat.groupName ?? "Group chat") : sender
                let body = chat.isGroup ? "\(sender): \(preview)" : preview

                let batch = db.batch()
                for uid in recipients {
                    let ref = db.collection("users").document(uid)
                        .collection("notifications").document(notificationId(for: chatId))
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

    // MARK: - Unread count

    func markAsRead(chatId: String, userId: String) {
        chatsCollection.document(chatId).updateData([
            "unreadCounts.\(userId)": 0
        ]) { error in
            if let error {
                print("❌ Mark as read failed:", error.localizedDescription)
            }
        }
        // Opening the chat also marks its notification as read (if there is one)
        db.collection("users").document(userId).collection("notifications")
            .document(notificationId(for: chatId))
            .updateData(["isRead": true]) { _ in }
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
            }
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

    /// Removes you from a group (members, admins and unread counts).
    func leaveGroup(chatId: String, userId: String) async throws {
        try await chatsCollection.document(chatId).updateData([
            "participants": FieldValue.arrayRemove([userId]),
            "admins": FieldValue.arrayRemove([userId]),
            "mutedBy": FieldValue.arrayRemove([userId]),
            "unreadCounts.\(userId)": FieldValue.delete()
        ])
    }

    /// Deletes a group and all its messages.
    func deleteGroup(chatId: String) async throws {
        let messages = try await messagesCollection(in: chatId).getDocuments()
        let batch = db.batch()
        for message in messages.documents {
            batch.deleteDocument(message.reference)
        }
        batch.deleteDocument(chatsCollection.document(chatId))
        try await batch.commit()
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
