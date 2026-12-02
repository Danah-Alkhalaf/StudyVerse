import Foundation
import Combine

/// What happened when someone tried to join with a code.
enum JoinResult {
    case joined(GroupModel)
    case notFound
    case full
}

/// The list of groups shared across the app.
/// For now it lives on the phone; later it can load from a server.
@MainActor
final class GroupStore: ObservableObject {
    @Published private(set) var groups: [GroupModel]

    init(groups: [GroupModel] = []) {
        self.groups = groups
    }

    /// Newest groups show at the top.
    func add(_ group: GroupModel) {
        groups.insert(group, at: 0)
    }

    /// Finds a group by its ID (always the latest version, with current members).
    func group(id: UUID) -> GroupModel? {
        groups.first { $0.id == id }
    }

    /// Finds a group by its invite code.
    func group(withCode code: String) -> GroupModel? {
        groups.first { $0.inviteCode == code.uppercased() }
    }

    /// Adds the player to the group with this code (if it exists and has room).
    func join(code: String, as playerName: String = "You") -> JoinResult {
        guard let index = groups.firstIndex(where: { $0.inviteCode == code.uppercased() }) else {
            return .notFound
        }
        if groups[index].memberNames.contains(playerName) {
            return .joined(groups[index])          // already in it
        }
        if groups[index].isFull {
            return .full
        }
        groups[index].memberNames.append(playerName)
        return .joined(groups[index])
    }

    /// A player leaves. If the host leaves, the whole group is closed.
    func leave(groupID: UUID, as playerName: String = "You") {
        guard let index = groups.firstIndex(where: { $0.id == groupID }) else { return }
        if groups[index].hostName == playerName {
            groups.remove(at: index)
        } else {
            groups[index].memberNames.removeAll { $0 == playerName }
        }
    }

    /// A random 6-character code that no existing group uses.
    /// Skips look-alike characters (O/0, I/1) so codes are easy to read.
    func makeUniqueInviteCode(length: Int = 6) -> String {
        let characters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        var code: String
        repeat {
            code = String((0..<length).map { _ in characters.randomElement()! })
        } while groups.contains { $0.inviteCode == code }
        return code
    }
}
