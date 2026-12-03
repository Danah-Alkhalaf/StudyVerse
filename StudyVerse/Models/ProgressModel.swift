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

struct ProgressModel: Codable, Equatable {
    var userId: String
    var xp: XPData = XPData()
    var coins: CoinsData = CoinsData()
    var streak: StreakData = StreakData()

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
