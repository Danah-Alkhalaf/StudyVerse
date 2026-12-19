//
//  QuizHistoryStore.swift
//  StudyVerse
//
//  Created by Noori on 25/11/2026.
//
//  Every quiz the student finished. Saved on the phone (so it shows instantly)
//  and in their account in Firestore (so it's there on any phone).
//
//  Firestore layout
//    users/{uid}/quizHistory/{resultId}  -> QuizAttempt
//

import SwiftUI
import Combine
import FirebaseAuth
import FirebaseFirestore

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

/// Every quiz the student finished, newest first. Starts empty.
@MainActor
final class QuizHistoryStore: ObservableObject {
    @Published private(set) var attempts: [QuizAttempt]
    /// false until the account's history has been read once (true right away in previews).
    @Published private(set) var isLoaded: Bool

    private let fileURL: URL?
    private let userID: String?
    private var listener: ListenerRegistration?

    /// The real store: loads what was saved on this phone.
    /// Pass the signed-in user's ID so each account keeps its own history.
    init(userID: String? = nil) {
        let fileName = userID.map { "quiz-history-\($0).json" } ?? "quiz-history.json"
        let url = URL.applicationSupportDirectory.appending(path: fileName)
        self.fileURL = url
        self.userID = userID
        self.attempts = Self.load(from: url)
        self.isLoaded = userID == nil
    }

    /// Previews only: uses the given attempts and never saves.
    init(previewAttempts: [QuizAttempt]) {
        self.fileURL = nil
        self.userID = nil
        self.attempts = previewAttempts
        self.isLoaded = true
    }

    var isEmpty: Bool { attempts.isEmpty }

    /// nil = all attempts
    func attempts(mode: QuizAttempt.Mode?) -> [QuizAttempt] {
        guard let mode else { return attempts }
        return attempts.filter { $0.mode == mode }
    }

    /// The student's attempt at this quiz, if they took it.
    func attempt(forQuizID quizID: UUID) -> QuizAttempt? {
        attempts.first { $0.quiz.id == quizID }
    }

    // MARK: - Account (Firestore)

    private var collection: CollectionReference? {
        guard let userID, !userID.isEmpty else { return nil }
        return Firestore.firestore().collection("users").document(userID).collection("quizHistory")
    }

    /// Starts reading the history saved in the student's account.
    /// Anything only on this phone (from before) is uploaded too.
    func connect() {
        guard listener == nil else { return }
        guard let collection, Auth.auth().currentUser?.uid == userID else {
            isLoaded = true
            return
        }
        listener = collection.addSnapshotListener { [weak self] snapshot, error in
            if let error {
                print("❌ Quiz history listener error:", error.localizedDescription)
            }
            let cloud = snapshot?.documents.compactMap { try? $0.data(as: QuizAttempt.self) }
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let cloud { self.merge(cloud) }
                self.isLoaded = true
            }
        }
    }

    func disconnect() {
        listener?.remove()
        listener = nil
    }

    // MARK: - Adding

    func add(_ attempt: QuizAttempt) {
        // Re-read the file first: another screen may have its own copy of this store.
        if let fileURL {
            attempts = Self.load(from: fileURL)
        }
        attempts.removeAll { $0.id == attempt.id }
        attempts.insert(attempt, at: 0)
        save()
        upload(attempt)
    }

    func clear() {
        attempts = []
        save()
    }

    // MARK: - Helpers

    /// Joins what's in the account with what's on this phone (no duplicates, newest first).
    private func merge(_ cloud: [QuizAttempt]) {
        let cloudIDs = Set(cloud.map(\.id))
        let onlyOnPhone = attempts.filter { !cloudIDs.contains($0.id) }
        onlyOnPhone.forEach(upload)

        attempts = (cloud + onlyOnPhone).sorted { $0.result.completedAt > $1.result.completedAt }
        save()
    }

    private func upload(_ attempt: QuizAttempt) {
        guard let collection, Auth.auth().currentUser?.uid == userID else { return }
        do {
            try collection.document(attempt.id.uuidString).setData(from: attempt)
        } catch {
            print("❌ Couldn't save quiz history:", error.localizedDescription)
        }
    }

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
