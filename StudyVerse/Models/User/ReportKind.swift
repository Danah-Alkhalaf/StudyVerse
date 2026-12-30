import Foundation

/// What is being reported. Reports are saved in the `reports` collection, which
/// Amnah's admin screens (ReportedContentView) read. (Task: 29 Nov)
///
/// reports/{reportId}:
///   type          "user" or "group"
///   reportedId    user ID or chat ID that was reported
///   reportedName  "@username" or the group name (easy for admins to read)
///   reporterId    who sent the report
///   reason        one of the reasons below
///   details       optional text
///   chatId        the group's chat ID (group reports)
///   status        "open" (admins can change it later)
///   createdAt     timestamp
enum ReportKind {
    case user
    case group

    var title: String {
        switch self {
        case .user: return "Report user"
        case .group: return "Report group"
        }
    }

    var subtitle: String {
        switch self {
        case .user: return "Why are you reporting this user? Reports are anonymous."
        case .group: return "Tell us what's wrong with this group. Our team reviews every report."
        }
    }

    var reasons: [String] {
        switch self {
        case .user: return ["Spam", "Harassment or bullying", "Inappropriate message", "Other"]
        case .group: return ["Spam or scams", "Cheating / exam leaks", "Harassment", "Other"]
        }
    }

    var firestoreValue: String {
        switch self {
        case .user: return "user"
        case .group: return "group"
        }
    }
}
