//
//  QuizRewardService.swift
//  StudyVerse
//
//  Owner: Malak
//
//  XP and study minutes for practice quizzes (Courses and quizzes shared in chat).
//
//  A quiz can be taken again, but it never pays the same XP twice: the best XP
//  earned on each quiz is remembered, and a retry only gives the improvement.
//      first try 60 XP -> +60,  retry 80 XP -> +20,  retry 80 XP -> +0
//  A quiz keeps its question ids when it's shared, so taking your own quiz
//  again from a chat counts as a retry too.
//
//  Firestore: users/{uid}/progress/quizRewards -> { bestXP: { quizKey: Int } }
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

struct QuizReward {
    let xp: Int             // XP added this time
    let isRetry: Bool       // this quiz already gave XP before

    /// Shown on the results screen.
    var message: String {
        xp == 0 && isRetry ? "+0 XP · already earned" : "+\(xp) XP"
    }
}

@MainActor
final class QuizRewardService {
    static let shared = QuizRewardService()
    private let db = Firestore.firestore()
    private init() {}

    /// Gives the XP and study minutes for a finished attempt.
    func reward(_ attempt: PracticeQuizViewModel, note: String) async throws -> QuizReward {
        guard let uid = Auth.auth().currentUser?.uid else { throw XPServiceError.notSignedIn }
        guard let quizKey = attempt.quiz.questions.first?.id else { return QuizReward(xp: 0, isRetry: false) }

        let ref = db.collection("users").document(uid).collection("progress").document("quizRewards")
        let saved = try await ref.getDocument().data()?["bestXP"] as? [String: Int]
        let best = saved?[quizKey] ?? 0
        let isRetry = best > 0
        let earned = attempt.xpEarned
        let gain = max(earned - best, 0)

        // Nothing answered: no XP and no study time.
        guard gain > 0 || attempt.answeredCount > 0 else { return QuizReward(xp: 0, isRetry: isRetry) }

        // Coins only the first time a quiz pays out (nil = the usual amount).
        try await XPService.shared.award(.quizCompleted, xp: gain, coins: gain > 0 && !isRetry ? nil : 0,
                                         note: note, minutes: attempt.studyMinutes)
        if gain > 0 {
            do {
                try await ref.setData(["bestXP": [quizKey: earned]], merge: true)
            } catch {
                print("❌ Couldn't save the best XP for this quiz:", error.localizedDescription)
            }
        }
        return QuizReward(xp: gain, isRetry: isRetry)
    }
}
