//
//  NotificationService.swift
//  StudyVerse
//
//  Branch: feature/notification-service
//  Owner: Fatima Hajeeh
//
//  Local notifications (the lock-screen reminders): quiz reminders, daily task
//  reminder, streak alert and weekly summary. Respects quiet hours and the
//  toggles in NotificationSettings.
//
//  SETUP: touch `NotificationService.shared` once when the app starts
//  (for example in your App's init) so banners also show while the app is open.
//

import Foundation
import UserNotifications
import UIKit
import Combine

@MainActor
final class NotificationService: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    @Published private(set) var status: UNAuthorizationStatus = .notDetermined
    private let center = UNUserNotificationCenter.current()
    private let prefix = "sv-"          // every request we create starts with this

    private override init() {
        super.init()
        center.delegate = self
    }

    // MARK: Permission

    var isDenied: Bool { status == .denied }
    var isAllowed: Bool { status == .authorized || status == .provisional }

    func refreshStatus() async {
        status = await center.notificationSettings().authorizationStatus
    }

    /// Shows the iOS permission prompt the first time only. Returns true if allowed.
    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        await refreshStatus()
        if status == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            await refreshStatus()
        }
        return isAllowed
    }

    func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }

    // Show the banner even when the app is open.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    // MARK: Rebuild everything from the settings

    func reschedule(settings: NotificationSettings, upcomingQuizzes: [QuizReminder], streak: Int) async {
        await removeAll()
        await refreshStatus()
        guard isAllowed else { return }

        if settings.taskReminders { await addDailyTaskReminder(settings) }
        if settings.weeklySummary { await addWeeklySummary(settings) }
        if settings.streakAlerts  { await addStreakAlert(streak: streak, settings) }
        if settings.quizReminders {
            for quiz in upcomingQuizzes { await addQuizReminders(quiz, settings) }
        }
    }

    func removeAll() async {
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
    }

    // MARK: Quiz reminders (call this when a teacher schedules a quiz)

    func scheduleQuizReminders(_ quiz: QuizReminder, settings: NotificationSettings = .load()) async {
        guard settings.quizReminders, await requestAuthorizationIfNeeded() else { return }
        await addQuizReminders(quiz, settings)
    }

    /// Per-quiz switch used by "Remind me 1 hour before" on the reminder screen.
    func setHourBeforeReminder(for quiz: QuizReminder, enabled: Bool, settings: NotificationSettings = .load()) async {
        let id = quizID(quiz, "hour")
        center.removePendingNotificationRequests(withIdentifiers: [id])
        if enabled { await addQuizReminder(quiz, offset: -3_600, suffix: "hour", settings) }
    }

    private func addQuizReminders(_ quiz: QuizReminder, _ settings: NotificationSettings) async {
        if settings.dayBefore  { await addQuizReminder(quiz, offset: -86_400, suffix: "day", settings) }
        if settings.hourBefore { await addQuizReminder(quiz, offset: -3_600, suffix: "hour", settings) }
    }

    private func addQuizReminder(_ quiz: QuizReminder, offset: TimeInterval, suffix: String,
                                 _ settings: NotificationSettings) async {
        let fire = adjustedForQuietHours(quiz.dueDate.addingTimeInterval(offset), settings)
        guard fire > .now, fire < quiz.dueDate else { return }

        let cal = Calendar.current
        let when: String
        if cal.isDate(fire, inSameDayAs: quiz.dueDate) { when = "today" }
        else if let next = cal.date(byAdding: .day, value: 1, to: fire), cal.isDate(next, inSameDayAs: quiz.dueDate) { when = "tomorrow" }
        else { when = "on \(quiz.dueDate.formatted(.dateTime.weekday(.wide)))" }

        await add(id: quizID(quiz, suffix),
                  title: "Quiz reminder from \(quiz.tutorName)",
                  body: "\(quiz.title) is due \(when) at \(quiz.dueDate.formatted(date: .omitted, time: .shortened)).",
                  components: components(for: fire), repeats: false)
    }

    private func quizID(_ quiz: QuizReminder, _ suffix: String) -> String { "\(prefix)quiz-\(quiz.key)-\(suffix)" }

    // MARK: Studyverse reminders

    private func addDailyTaskReminder(_ settings: NotificationSettings) async {
        let minutes = adjustedMinutes(settings.dailyReminderMinutes, settings)
        var parts = DateComponents()
        parts.hour = minutes / 60
        parts.minute = minutes % 60
        await add(id: "\(prefix)daily-task", title: "Time to study",
                  body: "You haven't finished today's quests yet. A few minutes keeps your streak alive.",
                  components: parts, repeats: true)
    }

    private func addWeeklySummary(_ settings: NotificationSettings) async {
        var parts = DateComponents()
        parts.weekday = 1                                   // Sunday
        let minutes = adjustedMinutes(18 * 60, settings)
        parts.hour = minutes / 60
        parts.minute = minutes % 60
        await add(id: "\(prefix)weekly-summary", title: "Your weekly summary",
                  body: "See your study hours and XP for this week.",
                  components: parts, repeats: true)
    }

    /// One alert at 8:00 PM today. Call `cancelStreakAlert()` once the student studies.
    func addStreakAlert(streak: Int, _ settings: NotificationSettings = .load()) async {
        guard streak > 0 else { return }
        let cal = Calendar.current
        let minutes = adjustedMinutes(20 * 60, settings)
        guard let fire = cal.date(byAdding: .minute, value: minutes, to: cal.startOfDay(for: .now)), fire > .now else { return }
        await add(id: "\(prefix)streak", title: "Streak at risk",
                  body: "Study today to keep your \(streak)-day streak.",
                  components: components(for: fire), repeats: false)
    }

    func cancelStreakAlert() {
        center.removePendingNotificationRequests(withIdentifiers: ["\(prefix)streak"])
    }

    // MARK: Helpers

    private func add(id: String, title: String, body: String, components: DateComponents, repeats: Bool) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    private func components(for date: Date) -> DateComponents {
        Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }

    /// A time of day inside quiet hours moves to the moment quiet hours end.
    private func adjustedMinutes(_ minutes: Int, _ settings: NotificationSettings) -> Int {
        settings.isQuiet(minutes: minutes) ? settings.quietEndMinutes : minutes
    }

    private func adjustedForQuietHours(_ date: Date, _ settings: NotificationSettings) -> Date {
        let cal = Calendar.current
        let minutes = cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
        guard settings.isQuiet(minutes: minutes) else { return date }
        var target = cal.date(byAdding: .minute, value: settings.quietEndMinutes, to: cal.startOfDay(for: date)) ?? date
        if target <= date { target = cal.date(byAdding: .day, value: 1, to: target) ?? target }
        return target
    }
}
