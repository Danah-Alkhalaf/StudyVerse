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
                     from senderId: String,
                     in chat: ChatModel,
                     onError: @escaping (Error) -> Void) {
        guard let chatId = chat.id else { return }

        let batch = db.batch()

        // 1. The new message
        let messageRef = messagesCollection(in: chatId).document()
        batch.setData([
            "senderId": senderId,
            "text": text,
            "timestamp": FieldValue.serverTimestamp()
        ], forDocument: messageRef)

        // 2. Chat preview + 1 unread for everyone except the sender
        var chatUpdates: [String: Any] = [
            "lastMessage": text,
            "lastSenderId": senderId,
            "lastMessageTime": FieldValue.serverTimestamp()
        ]
        for userId in chat.participants where userId != senderId {
            chatUpdates["unreadCounts.\(userId)"] = FieldValue.increment(Int64(1))
        }
        batch.updateData(chatUpdates, forDocument: chatsCollection.document(chatId))

        batch.commit { error in
            if let error {
                print("❌ Send failed:", error.localizedDescription)
                onError(error)
            }
        }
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
    }

    // MARK: - Users

    /// Reads a user from users/{userId} (Maira's field names). Cached after the first load.
    func fetchUser(id: String) async -> ChatUser? {
        if let cached = userCache[id] { return cached }
        do {
            let document = try await db.collection("users").document(id).getDocument()
            guard let data = document.data() else { return nil }
            let user = ChatUser(
                id: id,
                fullName: data["fullName"] as? String ?? "",
                username: data["username"] as? String ?? "",
                email: data["email"] as? String ?? "",
                role: data["role"] as? String ?? ""
            )
            userCache[id] = user
            return user
        } catch {
            print("❌ Couldn't load user \(id):", error.localizedDescription)
            return nil
        }
    }
}
