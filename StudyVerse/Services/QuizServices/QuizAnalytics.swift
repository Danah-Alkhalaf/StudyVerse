//
//  QuizAnalytics.swift
//  QuizTest
//
//  Created by Noori on 25/11/2026.
//

//
//  QuizAnalytics.swift
//  QuizTest
//

import Foundation

/// How a class did on one quiz (for tutors).
/// Give it the quiz and every student's result. Results for other quizzes are ignored.
struct QuizAnalytics {
    /// A score at or above this counts as a pass.
    static let passMark = 50

    enum Difficulty: String {
        case easy = "Easy"       // 80%+ got it right
        case medium = "Medium"   // 50–79%
        case hard = "Hard"       // under 50%
    }

    /// How everyone did on one question.
    struct QuestionStats: Identifiable {
        let question: QuestionModel
        let answered: Int
        let correct: Int
        let skipped: Int
        let hintsUsed: Int
        let averageTime: Double
        /// How many students picked each option (same order as the options).
        let answerCounts: [Int]

        var id: UUID { question.id }
        var seen: Int { answered + skipped }
        var wrong: Int { answered - correct }

        /// 0...1
        var correctRate: Double { seen > 0 ? Double(correct) / Double(seen) : 0 }
        var correctPercentage: Int { Int((correctRate * 100).rounded()) }

        var difficulty: Difficulty {
            if correctRate >= 0.8 { return .easy }
            if correctRate >= 0.5 { return .medium }
            return .hard
        }

        /// The wrong option picked most often (nil if nobody picked a wrong one).
        var mostCommonWrongAnswer: Int? {
            answerCounts.indices
                .filter { $0 != question.correctAnswerIndex && answerCounts[$0] > 0 }
                .max { answerCounts[$0] < answerCounts[$1] }
        }
    }

    /// One bar of the score spread, e.g. "60–79%: 4 students".
    struct ScoreBucket: Identifiable {
        let lower: Int
        let upper: Int
        let count: Int

        var id: Int { lower }
        var label: String { "\(lower)–\(upper)%" }
    }

    let quiz: QuizModel
    let results: [QuizResultModel]

    init(quiz: QuizModel, results: [QuizResultModel]) {
        self.quiz = quiz
        self.results = results.filter { $0.quizID == quiz.id }
    }

    // MARK: - Students
    var participantCount: Int { results.count }
    var hasData: Bool { !results.isEmpty }

    /// Percent of the class that took it (0–100).
    func completionRate(classSize: Int) -> Int {
        guard classSize > 0 else { return 0 }
        return min(100, Int((Double(participantCount) / Double(classSize) * 100).rounded()))
    }

    // MARK: - Scores
    private var percentages: [Int] { results.map(\.percentage) }

    var averagePercentage: Int {
        Int(Self.mean(percentages.map(Double.init)).rounded())
    }

    var medianPercentage: Int {
        let sorted = percentages.sorted()
        guard !sorted.isEmpty else { return 0 }
        let middle = sorted.count / 2
        if sorted.count.isMultiple(of: 2) {
            return Int((Double(sorted[middle - 1] + sorted[middle]) / 2).rounded())
        }
        return sorted[middle]
    }

    var highestPercentage: Int? { percentages.max() }
    var lowestPercentage: Int? { percentages.min() }

    /// How spread out the scores are (in percentage points). Small = everyone scored about the same.
    var standardDeviation: Double {
        let values = percentages.map(Double.init)
        guard !values.isEmpty else { return 0 }
        let average = Self.mean(values)
        let squaredDifferences = values.map { ($0 - average) * ($0 - average) }
        return Self.mean(squaredDifferences).squareRoot()
    }

    /// Percent of students who scored at least the pass mark (0–100).
    var passRate: Int {
        guard hasData else { return 0 }
        let passed = percentages.filter { $0 >= Self.passMark }.count
        return Int((Double(passed) / Double(participantCount) * 100).rounded())
    }

    var perfectCount: Int { results.filter(\.isPerfect).count }

    var averagePoints: Int {
        Int(Self.mean(results.map { Double($0.points) }).rounded())
    }

    /// Seconds a student spent on the whole quiz, on average.
    var averageTotalTime: Double {
        Self.mean(results.map(\.totalTime))
    }

    var hintsPerStudent: Double {
        Self.mean(results.map { Double($0.hintsUsed) })
    }

    /// 0–19, 20–39, 40–59, 60–79, 80–100
    var scoreDistribution: [ScoreBucket] {
        let ranges = [(0, 19), (20, 39), (40, 59), (60, 79), (80, 100)]
        return ranges.map { lower, upper in
            ScoreBucket(
                lower: lower,
                upper: upper,
                count: percentages.filter { $0 >= lower && $0 <= upper }.count
            )
        }
    }

    // MARK: - Questions
    var questionStats: [QuestionStats] {
        quiz.questions.map { question in
            let records = results.compactMap { result in
                result.questionResults.first { $0.questionID == question.id }
            }

            var counts = Array(repeating: 0, count: question.options.count)
            for record in records {
                if let selected = record.selectedIndex, counts.indices.contains(selected) {
                    counts[selected] += 1
                }
            }

            return QuestionStats(
                question: question,
                answered: records.filter(\.wasAnswered).count,
                correct: records.filter(\.isCorrect).count,
                skipped: records.filter { !$0.wasAnswered }.count,
                hintsUsed: records.filter(\.usedHint).count,
                averageTime: Self.mean(records.map(\.secondsTaken)),
                answerCounts: counts
            )
        }
    }

    /// The question the fewest students got right.
    var hardestQuestion: QuestionStats? {
        questionStats.filter { $0.seen > 0 }.min { $0.correctRate < $1.correctRate }
    }

    /// The question the most students got right.
    var easiestQuestion: QuestionStats? {
        questionStats.filter { $0.seen > 0 }.max { $0.correctRate < $1.correctRate }
    }

    // MARK: - Ranking
    /// Best first: most points, then most correct, then fastest.
    var leaderboard: [QuizResultModel] {
        results.sorted { $0.ranksAhead(of: $1) }
    }

    // MARK: - Helpers
    static func mean(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }
}
