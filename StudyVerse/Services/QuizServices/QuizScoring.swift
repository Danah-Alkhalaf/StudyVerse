//
//  QuizScoring.swift
//  QuizTest
//

import Foundation

/// Points rules. XP rules live in XPSystem.swift, coin rules in CoinSystem.swift.
enum QuizScoring {
    // MARK: - Points (used for Ranking)
    static let basePoints = 100       // for a correct answer
    static let maxSpeedBonus = 50     // answering instantly gets the full bonus
    static let hintPenalty = 25       // taken off if a hint was used on that question

    /// Points for one question.
    /// Wrong or unanswered = 0. Correct = 100 + speed bonus − hint penalty.
    static func points(isCorrect: Bool, secondsLeft: Double, secondsAllowed: Int, usedHint: Bool) -> Int {
        guard isCorrect else { return 0 }

        let speed = secondsAllowed > 0
            ? min(1, max(0, secondsLeft / Double(secondsAllowed)))
            : 0
        let speedBonus = Int((Double(maxSpeedBonus) * speed).rounded())
        let penalty = usedHint ? hintPenalty : 0

        return max(0, basePoints + speedBonus - penalty)
    }

    static func isPerfect(correct: Int, total: Int) -> Bool {
        total > 0 && correct == total
    }

    /// Builds the final result from each question's record.
    /// `bonusXP` / `bonusCoins` = daily and streak bonuses worked out from the student's history.
    static func makeResult(
        for quiz: QuizModel,
        records: [QuestionResult],
        bonusXP: [XPItem] = [],
        bonusCoins: [CoinItem] = []
    ) -> QuizResultModel {
        let total = quiz.questionCount

        let xp = XPBreakdown(items: XPRules.quizItems(
            records: records,
            totalQuestions: total,
            secondsPerQuestion: quiz.secondsPerQuestion
        ) + bonusXP)

        let coins = CoinBreakdown(items: CoinRules.quizItems(
            records: records,
            totalQuestions: total
        ) + bonusCoins)

        return QuizResultModel(
            quizID: quiz.id,
            quizTitle: quiz.title,
            questionResults: records,
            totalQuestions: total,
            points: records.reduce(0) { $0 + $1.points },
            xpEarned: xp.total,
            coinsEarned: coins.total,
            xpBreakdown: xp,
            coinBreakdown: coins
        )
    }
}
