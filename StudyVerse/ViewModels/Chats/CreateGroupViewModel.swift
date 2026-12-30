import Foundation
import Observation
import PhotosUI
import SwiftUI      // PhotosPickerItem needs both PhotosUI and SwiftUI

/// Data for the 2-step Create Group flow: pick members, then name the group. (Task: 28 Nov)
@MainActor
@Observable
final class CreateGroupViewModel {
    static let maxNameLength = 30

    let currentUserId: String

    // Step 1 — members
    var me: ChatUser?
    var suggested: [ChatUser] = []
    var everyone: [ChatUser] = []
    var selectedIds: [String] = []      // keeps the order people were picked
    var searchText = ""
    var isLoading = true

    // Step 2 — details
    var groupName = ""
    var tutorsOnly = false
    var photo: String?                  // small base64 JPEG (GroupPhoto)
    var isLoadingPhoto = false
    var photoError: String?
    var nameError: String?
    var isCreating = false
    var errorMessage: String?

    init(currentUserId: String) {
        self.currentUserId = currentUserId
    }

    func load() async {
        let allUsers = await ChatService.shared.fetchAllUsers()
        me = allUsers.first { $0.id == currentUserId }

        let people = allUsers
            .filter { $0.id != currentUserId && $0.canBeAddedToGroups }
            .sorted { $0.handle.localizedCaseInsensitiveCompare($1.handle) == .orderedAscending }

        let recentIds = await ChatService.shared.recentDirectContacts(for: currentUserId)
        suggested = Array(recentIds.compactMap { id in people.first { $0.id == id } }.prefix(3))
        everyone = people.filter { person in !suggested.contains { $0.id == person.id } }
        isLoading = false
    }

    /// Hides people who are already in the group (used by "Add Members").
    func exclude(_ ids: [String]) {
        suggested.removeAll { ids.contains($0.id) }
        everyone.removeAll { ids.contains($0.id) }
    }

    var currentUserIsTutor: Bool {
        me?.isTutor ?? false
    }

    // MARK: - Search

    var visibleSuggested: [ChatUser] { suggested.filter(matchesSearch) }
    var visibleTutors: [ChatUser] { everyone.filter { $0.isTutor && matchesSearch($0) } }
    var visibleStudents: [ChatUser] { everyone.filter { !$0.isTutor && matchesSearch($0) } }
    var hasNoResults: Bool { visibleSuggested.isEmpty && visibleTutors.isEmpty && visibleStudents.isEmpty }

    private func matchesSearch(_ user: ChatUser) -> Bool {
        guard !BlockList.shared.isBlocked(user.id) else { return false }   // blocked people are hidden
        return searchText.isEmpty
            || user.handle.localizedCaseInsensitiveContains(searchText)
            || user.fullName.localizedCaseInsensitiveContains(searchText)
    }

    // MARK: - Selecting members

    var selectedUsers: [ChatUser] {
        let all = suggested + everyone
        return selectedIds.compactMap { id in all.first { $0.id == id } }
    }

    func isSelected(_ user: ChatUser) -> Bool {
        selectedIds.contains(user.id)
    }

    func toggle(_ user: ChatUser) {
        if let index = selectedIds.firstIndex(of: user.id) {
            selectedIds.remove(at: index)
        } else {
            selectedIds.append(user.id)
        }
    }

    // MARK: - Creating

    func setPhoto(from item: PhotosPickerItem) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        do {
            photo = try await GroupPhoto.make(from: item)
            photoError = nil
        } catch {
            photoError = (error as? GroupPhoto.Failure ?? .unreadable).errorDescription
        }
    }

    func create() async -> ChatModel? {
        let name = groupName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            nameError = "Please enter a group name"
            return nil
        }

        isCreating = true
        defer { isCreating = false }
        do {
            return try await ChatService.shared.createGroup(
                name: name,
                createdBy: currentUserId,
                members: selectedIds,
                tutorsOnly: currentUserIsTutor && tutorsOnly,
                photo: photo
            )
        } catch {
            print("❌ Couldn't create group:", error.localizedDescription)
            errorMessage = "Couldn't create the group. Check your connection and try again."
            return nil
        }
    }
}
