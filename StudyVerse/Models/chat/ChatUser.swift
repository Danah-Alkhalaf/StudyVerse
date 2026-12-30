import Foundation

/// The user info the chat screens need, read from the `users` collection.
struct ChatUser: Identifiable {
    let id: String
    let fullName: String
    let username: String
    let email: String
    let role: String
    var avatar: AvatarConfig? = nil     // Maira's avatar (nil = initials)
    var status: String = ""             // account status, e.g. "approved" or "pending"

    /// "@noori" if the user has a username, otherwise their full name.
    var handle: String {
        if !username.isEmpty { return "@\(username)" }
        return fullName.isEmpty ? "Unknown user" : fullName
    }

    var isTutor: Bool {
        role.lowercased() == "tutor"
    }

    /// Tutors can only be added to groups once an admin has approved them.
    var canBeAddedToGroups: Bool {
        !isTutor || status == AccountStatus.approved.rawValue
    }
}
