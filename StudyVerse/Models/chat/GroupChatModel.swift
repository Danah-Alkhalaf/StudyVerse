import Foundation

/// Group chats use the same `ChatModel` as 1-to-1 chats (with `isGroup = true`),
/// so they share the chats list, the conversation screen and the unread logic.
/// This file holds the group-only helpers. (Task: 26 Nov)
///
/// Extra fields a group document has in Firestore — chats/{chatId}:
///   isGroup     Bool      true
///   groupName   String    e.g. "IT8108 – Section 2"
///   createdBy   String    user ID of whoever created the group
///   admins      [String]  user IDs who manage the group (the creator, by default)
///   tutorsOnly  Bool      true = only tutors can send messages
extension ChatModel {
    var memberCount: Int {
        participants.count
    }

    var isTutorsOnly: Bool {
        tutorsOnly ?? false
    }

    func isAdmin(_ userId: String) -> Bool {
        admins?.contains(userId) ?? false
    }
}
