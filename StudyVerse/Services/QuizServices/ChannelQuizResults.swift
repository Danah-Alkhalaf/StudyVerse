//
//  ChannelQuizResults.swift
//  StudyVerse
//
//  Created by Noori on 12/12/2026.
//
//  Saves students' results for quizzes a tutor assigned in a channel, so the
//  tutor can see them. One attempt per student: the document id is the
//  student's uid, and the Firestore rules only allow creating it once.
//
//  Firestore layout
//    channels/{channelId}/quizzes/{quizId}/attempts/{uid}  -> ChannelQuizAttempt
//

import Foundation
import FirebaseFirestore

/// One student's finished attempt at a channel quiz.
struct ChannelQuizAttempt: Identifiable, Codable, Hashable {
    var id: String { studentID }

    let studentID: String
    let studentName: String
    let result: QuizResultModel
    var submittedAt: Date = Date()
}

enum ChannelQuizResults {

    private static func attempts(channelID: String, quizID: UUID) -> CollectionReference {
        Firestore.firestore()
            .collection("channels").document(channelID)
            .collection("quizzes").document(quizID.uuidString)
            .collection("attempts")
    }

    // MARK: - Student

    /// Saves the student's attempt. Fails if they already submitted (the rules block a second one).
    static func submit(_ result: QuizResultModel, quizID: UUID, channelID: String, student: UserModel) async throws {
        guard let uid = student.id, !channelID.isEmpty else { return }
        let attempt = ChannelQuizAttempt(
            studentID: uid,
            studentName: student.fullName.isEmpty ? student.username : student.fullName,
            result: result
        )
        try await attempts(channelID: channelID, quizID: quizID).document(uid).setData(from: attempt)
    }

    /// Watches the student's own attempt (nil = not taken yet).
    static func listenToMyAttempt(quizID: UUID, channelID: String, studentID: String,
                                  onChange: @escaping (ChannelQuizAttempt?) -> Void) -> ListenerRegistration {
        attempts(channelID: channelID, quizID: quizID).document(studentID)
            .addSnapshotListener { snapshot, error in
                if let error {
                    print("❌ Attempt listener error:", error.localizedDescription)
                }
                guard let snapshot, snapshot.exists else {
                    onChange(nil)
                    return
                }
                onChange(try? snapshot.data(as: ChannelQuizAttempt.self))
            }
    }

    // MARK: - Tutor

    /// Watches every student's attempt at this quiz.
    static func listenToAttempts(quizID: UUID, channelID: String,
                                 onChange: @escaping ([ChannelQuizAttempt]) -> Void,
                                 onError: @escaping (Error) -> Void = { _ in }) -> ListenerRegistration {
        attempts(channelID: channelID, quizID: quizID)
            .addSnapshotListener { snapshot, error in
                if let error {
                    onError(error)
                    return
                }
                let items = snapshot?.documents.compactMap { try? $0.data(as: ChannelQuizAttempt.self) } ?? []
                onChange(items)
            }
    }
}
