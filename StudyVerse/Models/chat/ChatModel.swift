import Foundation
import FirebaseFirestore
import Combine

/// One conversation: either a 1-to-1 chat or a group chat.
/// Firestore path: chats/{chatId}
struct ChatModel: Identifiable, Codable {
    @DocumentID var id: String?
    var participants: [String]          // user IDs of everyone in the chat
    var isGroup: Bool
    var groupName: String?              // nil for 1-to-1 chats
    var lastMessage: String             // preview text for the chats list
    var lastMessageTime: Date?
    var lastSenderId: String?           // who sent the last message ("You: …" / "@dana: …")
    var unreadCounts: [String: Int]     // userId → number of unread messages

    // Group-only fields (nil for 1-to-1 chats) — see GroupChatModel.swift
    var createdBy: String?
    var admins: [String]?
    var tutorsOnly: Bool?
    var groupPhoto: String?             // small base64 JPEG, see GroupPhoto.swift
}
