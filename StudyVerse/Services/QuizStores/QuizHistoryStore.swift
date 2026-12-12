//
//  QuizHistoryStore.swift
//  StudyVerse
//
//  Created by Noori on 25/11/2026.
//

import SwiftUI
import Combine

/// One finished quiz in the student's history.
struct QuizAttempt: Identifiable, Codable, Hashable {
    enum Mode: String, Codable {
        case group     // played in a group
        case channel   // assigned by a tutor in a channel
    }

    var id: UUID { result.id }
    let quiz: QuizModel             // kept so the answers can be reviewed later
    let result: QuizResultModel
    let mode: Mode
    let channelName: String?        // only for channel quizzes

    /// "Group quiz" or the channel's name
    var subtitle: String {
        mode == .group ? "Group quiz" : (channelName ?? "Channel quiz")
    }
}

/// Every quiz the student finished, newest first.
/// Saved to the phone, so it's still there after the app closes. Starts empty.
@MainActor
final class QuizHistoryStore: ObservableObject {
    @Published private(set) var attempts: [QuizAttempt]

    private let fileURL: URL?

    /// The real store: loads what was saved before.
    /// Pass the signed-in user's ID so each account on the phone keeps its own history.
    init(userID: String? = nil) {
        let fileName = userID.map { "quiz-history-\($0).json" } ?? "quiz-history.json"
        let url = URL.applicationSupportDirectory.appending(path: fileName)
        self.fileURL = url
        self.attempts = Self.load(from: url)
    }

    /// Previews only: uses the given attempts and never saves.
    init(previewAttempts: [QuizAttempt]) {
        self.fileURL = nil
        self.attempts = previewAttempts
    }

    var isEmpty: Bool { attempts.isEmpty }

    func add(_ attempt: QuizAttempt) {
        // Re-read the file first: the channel quiz screens use their own copy of
        // this store, so this keeps one copy from wiping out the other's attempts.
        if let fileURL {
            attempts = Self.load(from: fileURL)
        }
        attempts.removeAll { $0.id == attempt.id }
        attempts.insert(attempt, at: 0)
        save()
    }

    func clear() {
        attempts = []
        save()
    }

    /// nil = all attempts
    func attempts(mode: QuizAttempt.Mode?) -> [QuizAttempt] {
        guard let mode else { return attempts }
        return attempts.filter { $0.mode == mode }
    }

    // MARK: - Saving
    private func save() {
        guard let fileURL else { return }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(attempts)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("Couldn't save quiz history: \(error)")
        }
    }

    private static func load(from url: URL) -> [QuizAttempt] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([QuizAttempt].self, from: data)) ?? []
    }
}

// MARK: - Lets the quiz screen save results without crashing previews that don't have a history
extension EnvironmentValues {
    @Entry var quizHistory: QuizHistoryStore? = nil
}

// MARK: - Samples (previews only)
extension QuizAttempt {
    static func previewSamples() -> [QuizAttempt] {
        let quiz = QuizModel.sample

        var recent = QuizResultModel.sample(for: quiz)
        recent.completedAt = Date().addingTimeInterval(-2 * 60 * 60)

        var older = QuizResultModel.sample(for: quiz)
        older.completedAt = Date().addingTimeInterval(-3 * 24 * 60 * 60)

        return [
            QuizAttempt(quiz: quiz, result: recent, mode: .channel, channelName: "Biology channel"),
            QuizAttempt(quiz: quiz, result: older, mode: .group, channelName: nil)
        ]
    }
}
