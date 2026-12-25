//
//  QuizCreateGroupViewModel.swift
//  StudyVerse
//

import Foundation
import Combine
import UIKit

/// The Create Group form: name, chosen quiz and a unique invite code.
@MainActor
final class QuizCreateGroupViewModel: ObservableObject {
    static let codeLength = 6

    @Published var groupName = "" {
        didSet {
            // Hide the error as soon as they start typing a name.
            if showNameError && !trimmedName.isEmpty { showNameError = false }
        }
    }
    @Published private(set) var selectedQuizID: UUID?
    @Published private(set) var inviteCode = ""
    @Published var showNameError: Bool
    /// Live mode: everyone answers the same question at the same time.
    @Published var isLive = false
    @Published private(set) var didCopy = false

    private var copyResetTask: Task<Void, Never>?

    init(showNameError: Bool = false) {
        self.showNameError = showNameError
    }

    // MARK: - Setup
    /// Makes a code no other group has, and selects the first saved quiz.
    func prepare(library: LibraryStore, groups: GroupStore) {
        if inviteCode.isEmpty {
            inviteCode = groups.makeUniqueInviteCode(length: Self.codeLength)
        }

        let selectionStillExists = library.quizzes.contains { $0.id == selectedQuizID }
        if !selectionStillExists {
            selectedQuizID = library.quizzes.first?.id
        }
    }

    // MARK: - What the screen shows
    var trimmedName: String { groupName.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Needs a quiz. A missing name is shown as an error when they tap Create.
    var canCreate: Bool { selectedQuizID != nil }

    /// "K7P2QX" → ["K", "7", "P", "2", "Q", "X"]
    var codeCharacters: [String] { inviteCode.map { String($0) } }

    var shareMessage: String {
        let name = trimmedName.isEmpty ? "my group" : "\"\(trimmedName)\""
        return "Join \(name) on StudyVerse! Open Group Quiz → Join Group and enter the code \(inviteCode)."
    }

    // MARK: - Actions
    func select(_ quiz: QuizModel) {
        selectedQuizID = quiz.id
    }

    /// Makes a fresh random code (never the same as the current one, never one another group uses).
    func newCode(groups: GroupStore) {
        var code = groups.makeUniqueInviteCode(length: Self.codeLength)
        while code == inviteCode {
            code = groups.makeUniqueInviteCode(length: Self.codeLength)
        }
        inviteCode = code
        didCopy = false
    }

    func copyCode() {
        UIPasteboard.general.string = inviteCode
        didCopy = true

        copyResetTask?.cancel()
        copyResetTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled else { return }
            self?.didCopy = false
        }
    }

    /// Builds the group, or shows the name error and returns nil.
    /// A copy of the chosen quiz goes inside the group, so friends can play it too.
    func createGroup(hostID: String, hostName: String, library: LibraryStore) -> GroupModel? {
        guard !trimmedName.isEmpty else {
            showNameError = true
            return nil
        }
        guard let quiz = library.quizzes.first(where: { $0.id == selectedQuizID }) else { return nil }

        return GroupModel(
            name: trimmedName,
            hostID: hostID,
            hostName: hostName,
            inviteCode: inviteCode,
            quiz: quiz,
            memberIDs: [hostID],
            memberNames: [hostName],
            isLive: isLive
        )
    }
}
