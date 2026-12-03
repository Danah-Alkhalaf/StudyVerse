//
//  StudentProgress.swift
//  QuizTest
//
//  Created by Noori on 25/11/2026.
//

//
//  StudentProgress.swift
//  QuizTest
//

import Foundation

/// One student's progress over time, worked out from their quiz history.
struct StudentProgress {
    enum Trend {
        case improving, steady, declining, notEnoughData

        var label: String {
            switch self {
            case .improving: return "Improving"
            case .steady: return "Steady"
            case .declining: return "Declining"
            case .notEnoughData: return "Not enough quizzes yet"
            }
        }
    }

    /// Quizzes finished on one day.
    struct DayActivity: Identifiable {
        let day: Date
        let count: Int
        var id: Date { day }
    }

    /// How many recent quizzes to compare for the trend.
    static let trendWindow = 3
    /// The average has to move this many points to count as improving or declining.
    static let trendThreshold = 5.0

    /// Oldest first.
    let attempts: [QuizAttempt]

    init(attempts: [QuizAttempt]) {
        self.attempts = attempts.sorted { $0.result.completedAt < $1.result.completedAt }
    }

    private var results: [QuizResultModel] { attempts.map(\.result) }

    // MARK: - Totals
    var quizzesTaken: Int { attempts.count }
    var hasData: Bool { !attempts.isEmpty }

    var averagePercentage: Int {
        Int(QuizAnalytics.mean(results.map { Double($0.percentage) }).rounded())
    }

    var bestPercentage: Int { results.map(\.percentage).max() ?? 0 }

    /// Correct answers out of every question answered, across all quizzes (0–100).
    var accuracy: Int {
        let totalQuestions = results.reduce(0) { $0 + $1.totalQuestions }
        guard totalQuestions > 0 else { return 0 }
        let totalCorrect = results.reduce(0) { $0 + $1.correctCount }
        return Int((Double(totalCorrect) / Double(totalQuestions) * 100).rounded())
    }

    var totalXP: Int { results.reduce(0) { $0 + $1.xpEarned } }
    var totalCoins: Int { results.reduce(0) { $0 + $1.coinsEarned } }
    var totalPoints: Int { results.reduce(0) { $0 + $1.points } }
    var perfectScores: Int { results.filter(\.isPerfect).count }

    /// Seconds per question, across every quiz.
    var averageTimePerQuestion: Double {
        let questionCount = results.reduce(0) { $0 + $1.questionResults.count }
        guard questionCount > 0 else { return 0 }
        return results.reduce(0) { $0 + $1.totalTime } / Double(questionCount)
    }

    var hintsPerQuiz: Double {
        QuizAnalytics.mean(results.map { Double($0.hintsUsed) })
    }

    /// Average score for just group or just channel quizzes (nil if none).
    func averagePercentage(for mode: QuizAttempt.Mode) -> Int? {
        let scores = attempts.filter { $0.mode == mode }.map { Double($0.result.percentage) }
        guard !scores.isEmpty else { return nil }
        return Int(QuizAnalytics.mean(scores).rounded())
    }

    // MARK: - Trend
    /// Compares the last 3 quizzes with the 3 before them.
    var trend: Trend {
        let scores = results.map { Double($0.percentage) }
        guard scores.count > Self.trendWindow else { return .notEnoughData }

        let recent = scores.suffix(Self.trendWindow)
        let earlier = scores.dropLast(Self.trendWindow).suffix(Self.trendWindow)
        let change = QuizAnalytics.mean(Array(recent)) - QuizAnalytics.mean(Array(earlier))

        if change >= Self.trendThreshold { return .improving }
        if change <= -Self.trendThreshold { return .declining }
        return .steady
    }

    // MARK: - Activity
    /// Days in a row with at least one quiz. A streak stays alive until the end of today.
    func dayStreak(today: Date = Date(), calendar: Calendar = .current) -> Int {
        let quizDays = Set(results.map { calendar.startOfDay(for: $0.completedAt) })
        var day = calendar.startOfDay(for: today)

        // No quiz yet today? The streak can still continue from yesterday.
        if !quizDays.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day),
                  quizDays.contains(yesterday) else { return 0 }
            day = yesterday
        }

        var streak = 0
        while quizDays.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    /// Quizzes per day for the last 7 days, oldest first (today is last).
    func weeklyActivity(today: Date = Date(), calendar: Calendar = .current) -> [DayActivity] {
        let start = calendar.startOfDay(for: today)
        return (0..<7).reversed().compactMap { daysAgo in
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: start) else { return nil }
            let count = results.filter { calendar.isDate($0.completedAt, inSameDayAs: day) }.count
            return DayActivity(day: day, count: count)
        }
    }
}
