//
//  NotificationSettings.swift
//  StudyVerse
//
//  Branch: feature/notifications
//  Owner: Fatima Hajeeh
//
//  Saved on the phone (UserDefaults, so reminders work offline) and copied to
//  Firestore at users/{uid}/settings/notifications.
//

import Foundation

struct NotificationSettings: Codable, Equatable {
    // From your teacher
    var quizReminders = true
    var dayBefore = true
    var hourBefore = true

    // From Studyverse
    var taskReminders = true
    var streakAlerts = true
    var weeklySummary = false
    var dailyReminderMinutes = 18 * 60          // 6:00 PM

    // Quiet hours
    var quietHoursOn = true
    var quietStartMinutes = 22 * 60             // 10:00 PM
    var quietEndMinutes = 7 * 60                // 7:00 AM

    var anyEnabled: Bool { quizReminders || taskReminders || streakAlerts || weeklySummary }

    /// True if a time of day (minutes since midnight) falls inside quiet hours.
    func isQuiet(minutes: Int) -> Bool {
        guard quietHoursOn else { return false }
        return quietStartMinutes > quietEndMinutes
            ? (minutes >= quietStartMinutes || minutes < quietEndMinutes)      // crosses midnight
            : (minutes >= quietStartMinutes && minutes < quietEndMinutes)
    }

    var quietSummary: String {
        "\(Self.date(fromMinutes: quietStartMinutes).formatted(date: .omitted, time: .shortened)) to "
        + "\(Self.date(fromMinutes: quietEndMinutes).formatted(date: .omitted, time: .shortened))"
    }

    // MARK: Time helpers (for DatePicker bindings)

    static func date(fromMinutes minutes: Int) -> Date {
        let cal = Calendar.current
        return cal.date(byAdding: .minute, value: minutes, to: cal.startOfDay(for: .now)) ?? .now
    }

    static func minutes(from date: Date) -> Int {
        let cal = Calendar.current
        return cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
    }

    // MARK: Local storage

    private static let storageKey = "studyverse.notificationSettings"

    static func load() -> NotificationSettings {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode(NotificationSettings.self, from: data) else {
            return NotificationSettings()
        }
        return saved
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
