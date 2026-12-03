//
//  QuizResultModel.swift
//  QuizTest
//

import Foundation

/// What happened on one question.
struct QuestionResult: Identifiable, Codable, Hashable {
    var id: UUID { questionID }

    let questionID: UUID
    let selectedIndex: Int?     // nil = no answer picked
    let isCorrect: Bool
    let secondsTaken: Double
    let usedHint: Bool
    let points: Int

    var wasAnswered: Bool { selectedIndex != nil }
}

/// The final result of one quiz attempt.
struct QuizResultModel: Identifiable, Codable, Hashable {
    var id = UUID()
    let quizID: UUID
    let quizTitle: String
    let questionResults: [QuestionResult]
    let totalQuestions: Int
    let points: Int
    let xpEarned: Int
    let coinsEarned: Int
    /// Where the XP came from. Optional so history saved before this existed still loads.
    var xpBreakdown: XPBreakdown? = nil
    /// Where the coins came from. Optional for the same reason.
    var coinBreakdown: CoinBreakdown? = nil
    var completedAt = Date()

    // MARK: - Counts
    var correctCount: Int { questionResults.filter(\.isCorrect).count }
    var wrongCount: Int { questionResults.filter { $0.wasAnswered && !$0.isCorrect }.count }
    var unansweredCount: Int { questionResults.filter { !$0.wasAnswered }.count }
    var hintsUsed: Int { questionResults.filter(\.usedHint).count }

    /// 0–100
    var percentage: Int {
        guard totalQuestions > 0 else { return 0 }
        return Int((Double(correctCount) / Double(totalQuestions) * 100).rounded())
    }

    var isPerfect: Bool { QuizScoring.isPerfect(correct: correctCount, total: totalQuestions) }

    // MARK: - Time
    var totalTime: Double { questionResults.reduce(0) { $0 + $1.secondsTaken } }

    var averageTime: Double {
        questionResults.isEmpty ? 0 : totalTime / Double(questionResults.count)
    }

    // MARK: - Answers by question (questionID → picked option)
    var answers: [UUID: Int] {
        questionResults.reduce(into: [:]) { dict, result in
            if let selected = result.selectedIndex { dict[result.questionID] = selected }
        }
    }

    // MARK: - Ranking order
    /// More points first. Ties: more correct answers, then the faster player.
    func ranksAhead(of other: QuizResultModel) -> Bool {
        if points != other.points { return points > other.points }
        if correctCount != other.correctCount { return correctCount > other.correctCount }
        return totalTime < other.totalTime
    }
}

// MARK: - Sample (previews only)
extension QuizResultModel {
    /// A made-up attempt at `quiz`: hint on question 1, question 2 wrong, the rest right.
    static func sample(for quiz: QuizModel) -> QuizResultModel {
        let records = quiz.questions.enumerated().map { index, question in
            let isCorrect = index != 1
            let usedHint = index == 0
            let secondsTaken = 8.0
            return QuestionResult(
                questionID: question.id,
                selectedIndex: isCorrect
                    ? question.correctAnswerIndex
                    : (question.correctAnswerIndex + 1) % max(1, question.options.count),
                isCorrect: isCorrect,
                secondsTaken: secondsTaken,
                usedHint: usedHint,
                points: QuizScoring.points(
                    isCorrect: isCorrect,
                    secondsLeft: Double(quiz.secondsPerQuestion) - secondsTaken,
                    secondsAllowed: quiz.secondsPerQuestion,
                    usedHint: usedHint
                )
            )
        }
        return QuizScoring.makeResult(
            for: quiz,
            records: records,
            bonusXP: [XPItem(kind: .firstToday, label: "First quiz today", amount: XPRules.firstQuizTodayBonus)],
            bonusCoins: [CoinItem(kind: .firstToday, label: "First quiz today", amount: CoinRules.firstQuizTodayBonus)]
        )
    }
}
