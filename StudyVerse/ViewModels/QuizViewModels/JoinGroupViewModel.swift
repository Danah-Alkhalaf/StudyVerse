//
//  JoinGroupViewModel.swift
//  QuizTest
//
//  Created by Noori on 22/11/2026.
//

import Foundation
import Combine
import UIKit

/// Logic for Join Group: cleans up the typed code and checks it.
@MainActor
final class JoinGroupViewModel: ObservableObject {
    enum JoinError {
        case notFound
        case full
    }

    static let codeLength = 6

    @Published var code: String {
        didSet {
            // Keep only letters/numbers, uppercase, max 6.
            let cleaned = JoinGroupViewModel.clean(code)
            if cleaned != code { code = cleaned }
            // Typing again hides the error.
            if error != nil && code != oldValue { error = nil }
        }
    }
    @Published private(set) var error: JoinError?

    init(code: String = "", error: JoinError? = nil) {
        self.code = JoinGroupViewModel.clean(code)
        self.error = error
    }

    var isComplete: Bool { code.count == Self.codeLength }
    var hasError: Bool { error != nil }

    /// One string per box (empty boxes get "").
    var boxes: [String] {
        (0..<Self.codeLength).map { index in
            index < code.count ? String(Array(code)[index]) : ""
        }
    }

    var errorTitle: String {
        switch error {
        case .notFound: return "No group found with this code."
        case .full: return "This group is full."
        case nil: return ""
        }
    }

    var errorDetail: String {
        switch error {
        case .notFound: return "Double-check the code with your host and give it another go."
        case .full: return "Ask the host to make room, or join another group."
        case nil: return ""
        }
    }

    func pasteFromClipboard() {
        if let text = UIPasteboard.general.string {
            code = text
        }
    }

    func tryAgain() {
        code = ""
        error = nil
    }

    /// Returns the group if joining worked; otherwise shows the right error.
    /// `playerName` must be the same name the lobby uses (PlayerStore.name),
    /// or the player shows up twice.
    func join(using store: GroupStore, as playerName: String) -> GroupModel? {
        guard isComplete else { return nil }
        switch store.join(code: code, as: playerName) {
        case .joined(let group):
            return group
        case .notFound:
            error = .notFound
            return nil
        case .full:
            error = .full
            return nil
        }
    }

    static func clean(_ text: String) -> String {
        String(text.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(codeLength))
    }
}
