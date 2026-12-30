//
//  ProgressModel.swift
//  StudyVerse
//
//  STAND-IN for Fatima's ProgressModel.
//  The file was missing from the merged project ("Cannot find type
//  'ProgressModel'"). It is rebuilt from how the other files use it
//  (XPService, StudentHomeViewModel, ProgressViewModel, AuthenticationService).
//  If Fatima has the original ProgressModel.swift, use hers: delete this file
//  and add hers instead.
//
//  Firestore path: users/{uid}/progress/summary
//

import Foundation
import Combine

struct StreakData: Codable, Equatable {
    var current: Int = 0
    var longest: Int = 0
    var lastActiveDate: Date?
}

/// Study counters used for profile badges (Quiz star, Bookworm, Top scorer).
/// Read by PublicProfileService and UserProfileViewModel.
struct StudyStats: Codable, Equatable {
    var quizzesCompleted: Int = 0
    var perfectScores: Int = 0
    var multiplayerWins: Int = 0
    var tasksCompleted: Int = 0
    var materialsStudied: Int = 0
    var totalStudyMinutes: Int = 0

    init(quizzesCompleted: Int = 0, perfectScores: Int = 0, multiplayerWins: Int = 0,
         tasksCompleted: Int = 0, materialsStudied: Int = 0, totalStudyMinutes: Int = 0) {
        self.quizzesCompleted = quizzesCompleted
        self.perfectScores = perfectScores
        self.multiplayerWins = multiplayerWins
        self.tasksCompleted = tasksCompleted
        self.materialsStudied = materialsStudied
        self.totalStudyMinutes = totalStudyMinutes
    }

    /// Any counter missing from Firestore counts as 0.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        quizzesCompleted  = try c.decodeIfPresent(Int.self, forKey: .quizzesCompleted) ?? 0
        perfectScores     = try c.decodeIfPresent(Int.self, forKey: .perfectScores) ?? 0
        multiplayerWins   = try c.decodeIfPresent(Int.self, forKey: .multiplayerWins) ?? 0
        tasksCompleted    = try c.decodeIfPresent(Int.self, forKey: .tasksCompleted) ?? 0
        materialsStudied  = try c.decodeIfPresent(Int.self, forKey: .materialsStudied) ?? 0
        totalStudyMinutes = try c.decodeIfPresent(Int.self, forKey: .totalStudyMinutes) ?? 0
    }

    private enum CodingKeys: String, CodingKey {
        case quizzesCompleted, perfectScores, multiplayerWins
        case tasksCompleted, materialsStudied, totalStudyMinutes
    }
}

struct ProgressModel: Codable, Equatable {
    var userId: String
    var xp: XPData = XPData()
    var coins: CoinsData = CoinsData()
    var streak: StreakData = StreakData()
    var stats: StudyStats = StudyStats()

    static func new(for userId: String) -> ProgressModel {
        ProgressModel(userId: userId)
    }

    /// Adds XP for an action and recalculates the level.
    @discardableResult
    mutating func awardXP(_ source: XPSource, amount: Int? = nil) -> XPGainResult {
        xp.add(amount ?? source.defaultAmount)
    }

    /// Call whenever the student does something that counts as studying today.
    mutating func registerActivity(on date: Date = .now) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)

        if let last = streak.lastActiveDate {
            let lastDay = calendar.startOfDay(for: last)
            let gap = calendar.dateComponents([.day], from: lastDay, to: today).day ?? 0
            if gap == 0 {
                // already counted today
            } else if gap == 1 {
                streak.current += 1
            } else {
                streak.current = 1
            }
        } else {
            streak.current = 1
        }
        streak.longest = max(streak.longest, streak.current)
        streak.lastActiveDate = date
    }
}

// MARK: - Decoding
// Older progress documents in Firestore have no "stats" field yet.
// Decoding them falls back to empty stats instead of failing.

extension ProgressModel {
    enum CodingKeys: String, CodingKey {
        case userId, xp, coins, streak, stats
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        userId = try c.decode(String.self, forKey: .userId)
        xp     = try c.decodeIfPresent(XPData.self, forKey: .xp) ?? XPData()
        coins  = try c.decodeIfPresent(CoinsData.self, forKey: .coins) ?? CoinsData()
        streak = try c.decodeIfPresent(StreakData.self, forKey: .streak) ?? StreakData()
        stats  = try c.decodeIfPresent(StudyStats.self, forKey: .stats) ?? StudyStats()
    }
}

// MARK: - Sample data for SwiftUI previews (StudentHomeView previews use `.preview`)

extension ProgressModel {
    static var preview: ProgressModel {
        var model = ProgressModel.new(for: "preview")
        model.xp = XPData(totalXP: 340, level: LevelCurve.level(forTotalXP: 340))
        model.coins = CoinsData(balance: 320, totalEarned: 400, totalSpent: 80)
        model.streak = StreakData(current: 5, longest: 12, lastActiveDate: .now)
        return model
    }
}
