//
//  ChannelServiceAI.swift
//  StudyVerse
//
//  Firestore reads and writes for AI material inside a channel:
//  saving generated notes / summary / flashcards / quiz, sharing them with
//  students, and assigning quizzes.
//
//  Firestore layout
//    channels/{channelId}/materials/{materialId}   -> MaterialModel (+ AI fields)
//    channels/{channelId}/quizzes/{quizId}         -> QuizModel (quizId = quiz.id.uuidString)
//    users/{uid}/notifications/{id}                -> AppNotification ("new material" / quiz reminder)
//

import Foundation
import FirebaseFirestore

extension ChannelService {

    private var store: Firestore { Firestore.firestore() }

    private func materialRef(_ materialId: String, in channelId: String) -> DocumentReference {
        store.collection("channels").document(channelId).collection("materials").document(materialId)
    }

    private func quizzes(of channelId: String) -> CollectionReference {
        store.collection("channels").document(channelId).collection("quizzes")
    }

    // MARK: - Materials

    /// Saves a new material and returns its id (needed to attach the generated content).
    func addMaterialReturningId(_ material: MaterialModel, to channelId: String) async throws -> String {
        let ref = store.collection("channels").document(channelId).collection("materials").document()
        try await ref.setData(from: material)
        return ref.documentID
    }

    /// Writes only the fields set in `patch`.
    func update(materialId: String, in channelId: String, with patch: MaterialPatch) async throws {
        try await materialRef(materialId, in: channelId).setData(from: patch, merge: true)
    }

    // MARK: - Quizzes

    func listenToQuizzes(of channelId: String,
                         onChange: @escaping ([QuizModel]) -> Void,
                         onError: @escaping (Error) -> Void = { _ in }) -> ListenerRegistration {
        quizzes(of: channelId).addSnapshotListener { snapshot, error in
            if let error {
                print("❌ Quizzes listener error:", error.localizedDescription)
                onError(error)
                return
            }
            let items: [QuizModel] = snapshot?.documents.compactMap { document in
                do {
                    return try document.data(as: QuizModel.self)
                } catch {
                    print("❌ Couldn't read quiz \(document.documentID):", error)
                    return nil
                }
            } ?? []
            onChange(items)
        }
    }

    /// Creates (or replaces) the channel's copy of the quiz and links it to the material.
    func assign(_ quiz: QuizModel, fromMaterial materialId: String, to channelId: String) async throws {
        let quizId = quiz.id.uuidString
        let batch = store.batch()
        try batch.setData(from: quiz, forDocument: quizzes(of: channelId).document(quizId))
        batch.setData(["quizId": quizId], forDocument: materialRef(materialId, in: channelId), merge: true)
        try await batch.commit()
    }

    /// Replaces the questions of an assigned quiz (used when the tutor edits before it opens).
    func updateQuestions(_ questions: [QuestionModel], ofQuiz quizId: String, in channelId: String) async throws {
        let encoded = try questions.map { try Firestore.Encoder().encode($0) }
        try await quizzes(of: channelId).document(quizId).updateData(["questions": encoded])
    }

    /// Takes the quiz out of the channel. The generated questions stay on the material.
    func unassignQuiz(_ quizId: String, fromMaterial materialId: String, in channelId: String) async throws {
        let batch = store.batch()
        batch.deleteDocument(quizzes(of: channelId).document(quizId))
        batch.updateData(["quizId": FieldValue.delete()], forDocument: materialRef(materialId, in: channelId))
        try await batch.commit()
    }

    func deleteQuiz(_ quizId: String, from channelId: String) async throws {
        try await quizzes(of: channelId).document(quizId).delete()
    }

    // MARK: - Notify students

    /// Adds an in-app notification for every student in the channel.
    /// Firestore allows 500 writes per batch, so big channels are split.
    func notify(studentIds: [String], notification: AppNotification) async throws {
        guard !studentIds.isEmpty else { return }
        for chunk in stride(from: 0, to: studentIds.count, by: 450).map({ Array(studentIds[$0..<min($0 + 450, studentIds.count)]) }) {
            let batch = store.batch()
            for uid in chunk {
                let ref = store.collection("users").document(uid).collection("notifications").document()
                try batch.setData(from: notification, forDocument: ref)
            }
            try await batch.commit()
        }
    }
}
