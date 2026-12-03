//
//  XPSystem.swift
//  QuizTest
//
//  Created by Noori on 25/11/2026.
//

//
//  XPSystem.swift
//  QuizTest
//

import Foundation

// MARK: - One line of XP ("3 correct answers +30")
struct XPItem: Codable, Hashable, Identifiable {
    enum Kind: String, Codable {
        case correct, perfect, speed, firstToday, streak, placement
    }

    let kind: Kind
    let label: String
    let amount: Int

    var id: Kind { kind }
}

/// Every source of XP for one quiz.
struct XPBreakdown: Codable, Hashable {
    var items: [XPItem]
    var total: Int { items.reduce(0) { $0 + $1.amount } }
}

// MARK: - How XP is earned
enum XPRules {
    static let perCorrect = 10
    static let perfectBonus = 20

    /// A correct answer using at most this share of the time counts as "speedy".
    static let speedyShare = 0.5
    static let perSpeedyAnswer = 5

    static let firstQuizTodayBonus = 10
    static let streakBonusPerDay = 5
    static let maxStreakBonus = 25

    static let placementBonus: [Int: Int] = [1: 15, 2: 10, 3: 5]

    /// XP from the quiz itself: correct answers, perfect score, speedy answers.
    static func quizItems(records: [QuestionResult], totalQuestions: Int, secondsPerQuestion: Int) -> [XPItem] {
        var items: [XPItem] = []

        let correct = records.filter(\.isCorrect).count
        if correct > 0 {
            items.append(XPItem(
                kind: .correct,
                label: correct == 1 ? "1 correct answer" : "\(correct) correct answers",
                amount: correct * perCorrect
            ))
        }

        if totalQuestions > 0 && correct == totalQuestions {
            items.append(XPItem(kind: .perfect, label: "Perfect score", amount: perfectBonus))
        }

        let speedyLimit = Double(secondsPerQuestion) * speedyShare
        let speedy = records.filter { $0.isCorrect && $0.secondsTaken <= speedyLimit }.count
        if speedy > 0 {
            items.append(XPItem(
                kind: .speed,
                label: speedy == 1 ? "1 speedy answer" : "\(speedy) speedy answers",
                amount: speedy * perSpeedyAnswer
            ))
        }

        return items
    }

    /// Daily bonuses. Only on the first quiz of the day, so they can't be farmed.
    /// `previousAttempts` = history *before* this quiz.
    static func bonusItems(previousAttempts: [QuizAttempt], now: Date = Date(), calendar: Calendar = .current) -> [XPItem] {
        let playedToday = previousAttempts.contains {
            calendar.isDate($0.result.completedAt, inSameDayAs: now)
        }
        guard !playedToday else { return [] }

        var items = [XPItem(kind: .firstToday, label: "First quiz today", amount: firstQuizTodayBonus)]

        // Streak up to yesterday, plus today's quiz.
        let streak = StudentProgress(attempts: previousAttempts).dayStreak(today: now, calendar: calendar) + 1
        if streak >= 2 {
            items.append(XPItem(
                kind: .streak,
                label: "\(streak)-day streak",
                amount: min(maxStreakBonus, (streak - 1) * streakBonusPerDay)
            ))
        }

        return items
    }

    /// Bonus for placing 1st, 2nd or 3rd in a group quiz (used once lobby sync exists).
    static func placementItem(rank: Int?) -> XPItem? {
        guard let rank, let amount = placementBonus[rank] else { return nil }
        return XPItem(kind: .placement, label: "\(QuizRanking.ordinal(rank)) place", amount: amount)
    }
}

// MARK: - Levels
/// Where a player is on the level ladder.
struct LevelInfo: Equatable {
    let level: Int
    let totalXP: Int

    var title: String { XPLevels.title(for: level) }
    var startXP: Int { XPLevels.xpRequired(for: level) }
    var nextLevelXP: Int { XPLevels.xpRequired(for: level + 1) }

    var xpIntoLevel: Int { totalXP - startXP }
    var xpForThisLevel: Int { nextLevelXP - startXP }
    var xpToNext: Int { max(0, nextLevelXP - totalXP) }

    /// 0...1 through the current level.
    var progress: Double {
        xpForThisLevel > 0 ? min(1, max(0, Double(xpIntoLevel) / Double(xpForThisLevel))) : 0
    }
}

enum XPLevels {
    static let titles = ["Beginner", "Learner", "Explorer", "Scholar", "Achiever",
                         "Expert", "Master", "Genius", "Legend"]

    /// Total XP needed to reach a level.
    /// Level 1: 0 · Level 2: 100 · Level 3: 250 · Level 4: 450 · Level 5: 700 …
    /// (each level needs 50 more XP than the one before)
    static func xpRequired(for level: Int) -> Int {
        guard level > 1 else { return 0 }
        return 25 * (level - 1) * (level + 2)
    }

    static func level(forXP xp: Int) -> Int {
        var level = 1
        while xpRequired(for: level + 1) <= xp {
            level += 1
        }
        return level
    }

    static func info(forXP xp: Int) -> LevelInfo {
        LevelInfo(level: level(forXP: max(0, xp)), totalXP: max(0, xp))
    }

    static func title(for level: Int) -> String {
        titles[min(max(level, 1), titles.count) - 1]
    }
}
