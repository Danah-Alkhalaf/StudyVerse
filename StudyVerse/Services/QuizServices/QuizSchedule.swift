//
//  QuizSchedule.swift
//  QuizTest
//
//  Created by Noori on 25/11/2026.
//

//
//  QuizSchedule.swift
//  QuizTest
//

import Foundation

/// Countdown and schedule text for assigned quizzes.
extension QuizModel {
    /// "Opens in 2h 15m", "Closes in 45m 10s", "Closed 2 days ago"
    func scheduleText(at now: Date = Date()) -> String {
        switch status(at: now) {
        case .scheduled:
            guard let startDate else { return "Opens soon" }
            return "Opens in \(Self.countdownText(startDate.timeIntervalSince(now)))"
        case .open:
            guard let endDate else { return "Open now" }
            return "Closes in \(Self.countdownText(endDate.timeIntervalSince(now)))"
        case .closed:
            guard let endDate else { return "Closed" }
            return "Closed \(endDate.formatted(.relative(presentation: .named)))"
        case .draft:
            return "Practice quiz"
        }
    }

    /// True when the quiz is open and closes within the next hour.
    func isClosingSoon(at now: Date = Date()) -> Bool {
        guard status(at: now) == .open, let endDate else { return false }
        return endDate.timeIntervalSince(now) <= 60 * 60
    }

    /// 1d 4h · 3h 20m · 12m 5s · 40s
    static func countdownText(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded(.up)))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60

        if days > 0 { return hours > 0 ? "\(days)d \(hours)h" : "\(days)d" }
        if hours > 0 { return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h" }
        if minutes > 0 { return "\(minutes)m \(seconds)s" }
        return "\(seconds)s"
    }
}
