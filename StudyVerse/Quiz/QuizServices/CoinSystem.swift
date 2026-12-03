//
//  CoinSystem.swift
//  QuizTest
//
//  Created by Noori on 25/11/2026.
//

//
//  CoinSystem.swift
//  QuizTest
//

import Foundation

// MARK: - One line of coins ("3 correct answers +3")
struct CoinItem: Codable, Hashable, Identifiable {
    enum Kind: String, Codable {
        case correct, perfect, noHints, firstToday, streak, placement
    }

    let kind: Kind
    let label: String
    let amount: Int

    var id: Kind { kind }
}

/// Every source of coins for one quiz.
struct CoinBreakdown: Codable, Hashable {
    var items: [CoinItem]
    var total: Int { items.reduce(0) { $0 + $1.amount } }
}

// MARK: - One change to the wallet ("+12 · Quiz: Chapter 3", "−5 · Hint")
struct QuizCoinTransaction: Identifiable, Hashable {
    let id = UUID()
    let date: Date
    /// Positive = earned, negative = spent.
    let amount: Int
    let reason: String
}

// MARK: - How coins are earned
enum CoinRules {
    static let perCorrect = 1
    static let perfectBonus = 5
    /// For finishing without hints (needs at least one right answer).
    static let noHintsBonus = 2

    static let firstQuizTodayBonus = 3
    static let streakBonusPerDay = 1
    static let maxStreakBonus = 5

    static let placementBonus: [Int: Int] = [1: 5, 2: 3, 3: 1]

    /// Coins from the quiz itself: correct answers, perfect score, no hints.
    static func quizItems(records: [QuestionResult], totalQuestions: Int) -> [CoinItem] {
        var items: [CoinItem] = []

        let correct = records.filter(\.isCorrect).count
        if correct > 0 {
            items.append(CoinItem(
                kind: .correct,
                label: correct == 1 ? "1 correct answer" : "\(correct) correct answers",
                amount: correct * perCorrect
            ))
        }

        if totalQuestions > 0 && correct == totalQuestions {
            items.append(CoinItem(kind: .perfect, label: "Perfect score", amount: perfectBonus))
        }

        let usedHints = records.contains(where: \.usedHint)
        if correct > 0 && !usedHints {
            items.append(CoinItem(kind: .noHints, label: "No hints used", amount: noHintsBonus))
        }

        return items
    }

    /// Daily bonuses. Only on the first quiz of the day, so they can't be farmed.
    /// `previousAttempts` = history *before* this quiz.
    static func bonusItems(previousAttempts: [QuizAttempt], now: Date = Date(), calendar: Calendar = .current) -> [CoinItem] {
        let playedToday = previousAttempts.contains {
            calendar.isDate($0.result.completedAt, inSameDayAs: now)
        }
        guard !playedToday else { return [] }

        var items = [CoinItem(kind: .firstToday, label: "First quiz today", amount: firstQuizTodayBonus)]

        // Streak up to yesterday, plus today's quiz.
        let streak = StudentProgress(attempts: previousAttempts).dayStreak(today: now, calendar: calendar) + 1
        if streak >= 2 {
            items.append(CoinItem(
                kind: .streak,
                label: "\(streak)-day streak",
                amount: min(maxStreakBonus, (streak - 1) * streakBonusPerDay)
            ))
        }

        return items
    }

    /// Bonus for placing 1st, 2nd or 3rd in a group quiz (used once lobby sync exists).
    static func placementItem(rank: Int?) -> CoinItem? {
        guard let rank, let amount = placementBonus[rank] else { return nil }
        return CoinItem(kind: .placement, label: "\(QuizRanking.ordinal(rank)) place", amount: amount)
    }

    /// Coins spent on hints during one quiz.
    static func hintSpending(for result: QuizResultModel, hintCost: Int) -> Int {
        result.hintsUsed * hintCost
    }
}
