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
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class NotificationService: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    @Published private(set) var status: UNAuthorizationStatus = .notDetermined
    private let center = UNUserNotificationCenter.current()
    private let prefix = "sv-"          // every request we create starts with this

    private override init() {
        super.init()
        center.delegate = self
        if FirebaseApp.app() != nil {                 // not configured in SwiftUI previews
            _ = Auth.auth().addStateDidChangeListener { [weak self] _, user in
                guard user == nil else { return }     // signed out: drop this user's reminders
                Task { @MainActor [weak self] in await self?.removeAll() }
            }
        }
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

    /// Reads the streak and upcoming quizzes, then schedules all reminders.
    func refreshReminders(keepingHourReminders: Bool = true) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let user = Firestore.firestore().collection("users").document(uid)
        var streak = 0
        var studiedToday = false
        var quizzes: [QuizReminder] = []
        var questDays: Set<Date> = []

        if let snapshot = try? await user.collection("progress").document("summary").getDocument(),
           let progress = try? snapshot.data(as: ProgressModel.self),
           let last = progress.streak.lastActiveDate {
            let cal = Calendar.current
            let gap = cal.dateComponents([.day], from: cal.startOfDay(for: last), to: cal.startOfDay(for: .now)).day ?? 0
            if gap <= 1 { streak = progress.streak.current }
            studiedToday = gap == 0
        }
        if let snapshot = try? await user.collection("notifications")
            .whereField("kind", isEqualTo: AppNotificationKind.quizReminder.rawValue).getDocuments() {
            quizzes = snapshot.documents
                .compactMap { try? $0.data(as: AppNotification.self).quiz }
                .filter { $0.dueDate > .now }
        }
        // Days in the next week that still have unfinished quests
        let today = Calendar.current.startOfDay(for: .now)
        if let end = Calendar.current.date(byAdding: .day, value: 7, to: today),
           let snapshot = try? await user.collection("studyTasks")
            .whereField("date", isGreaterThanOrEqualTo: Timestamp(date: today))
            .whereField("date", isLessThan: Timestamp(date: end)).getDocuments() {
            questDays = Set(snapshot.documents
                .compactMap { try? $0.data(as: StudyTask.self) }
                .filter { !$0.isDone }
                .map { Calendar.current.startOfDay(for: $0.date) })
        }
        await reschedule(settings: .load(), upcomingQuizzes: quizzes, streak: streak,
                         studiedToday: studiedToday, questDays: questDays, keepingHourReminders: keepingHourReminders)
    }

    func reschedule(settings: NotificationSettings, upcomingQuizzes: [QuizReminder], streak: Int,
                    studiedToday: Bool = false, questDays: Set<Date> = [],
                    keepingHourReminders: Bool = false) async {
        // "Remind me 1 hour before" switches set on one quiz survive an automatic refresh.
        await removeAll(keepingHourReminders: keepingHourReminders && settings.quizReminders)
        await refreshStatus()
        guard isAllowed else { return }

        if settings.taskReminders { await addTaskReminders(on: questDays, settings) }
        if settings.weeklySummary { await addWeeklySummary(settings) }
        if settings.streakAlerts  { await addStreakAlert(streak: streak, studiedToday: studiedToday, settings) }
        if settings.quizReminders {
            for quiz in upcomingQuizzes { await addQuizReminders(quiz, settings) }
        }
    }

    func removeAll(keepingHourReminders: Bool = false) async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter {
            $0.hasPrefix(prefix) && !(keepingHourReminders && $0.hasSuffix("-hour"))
        }
        center.removePendingNotificationRequests(withIdentifiers: ids)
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

    // MARK: StudyVerse reminders

    /// One reminder for each coming day that still has unfinished quests (rebuilt when a
    /// quest is completed or the plan changes), so it never fires after they're done.
    private func addTaskReminders(on days: Set<Date>, _ settings: NotificationSettings) async {
        let minutes = adjustedMinutes(settings.dailyReminderMinutes, settings)
        let cal = Calendar.current
        for day in days {
            guard let fire = cal.date(byAdding: .minute, value: minutes, to: day), fire > .now else { continue }
            let parts = cal.dateComponents([.year, .month, .day], from: day)
            await add(id: "\(prefix)daily-task-\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)",
                      title: "Time to study",
                      body: "You haven't finished today's quests yet. A few minutes keeps your streak alive.",
                      components: components(for: fire), repeats: false)
        }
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

    /// One alert at 8:00 PM: today, or tomorrow if the student already studied today.
    func addStreakAlert(streak: Int, studiedToday: Bool = false, _ settings: NotificationSettings = .load()) async {
        guard streak > 0 else { return }
        let cal = Calendar.current
        let minutes = adjustedMinutes(20 * 60, settings)
        let today = cal.startOfDay(for: .now)
        guard let day = cal.date(byAdding: .day, value: studiedToday ? 1 : 0, to: today),
              let fire = cal.date(byAdding: .minute, value: minutes, to: day), fire > .now else { return }
        await add(id: "\(prefix)streak", title: "Streak at risk",
                  body: "Study today to keep your \(streak)-day streak.",
                  components: components(for: fire), repeats: false)
    }

    func cancelStreakAlert() {
        center.removePendingNotificationRequests(withIdentifiers: ["\(prefix)streak"])
    }

    // MARK: Sound (Settings -> Notification sound)

    private static let soundKey = "studyverse.notificationSound"

    /// Saved on the phone, so reminders scheduled offline follow it too. On by default.
    private var soundOn: Bool { UserDefaults.standard.object(forKey: Self.soundKey) as? Bool ?? true }

    /// Saves the choice and applies it to the reminders that are already scheduled.
    func setSound(_ isOn: Bool) {
        guard isOn != soundOn else { return }
        UserDefaults.standard.set(isOn, forKey: Self.soundKey)
        Task {
            for request in await center.pendingNotificationRequests() where request.identifier.hasPrefix(prefix) {
                guard let content = request.content.mutableCopy() as? UNMutableNotificationContent else { continue }
                content.sound = soundOn ? .default : nil
                // Same id: replaces the old request.
                try? await center.add(UNNotificationRequest(identifier: request.identifier, content: content,
                                                            trigger: request.trigger))
            }
        }
    }

    // MARK: On / off (Settings -> Push notifications)

    private static let pushKey = "studyverse.pushNotifications"

    /// Saved on the phone. On by default.
    private var pushOn: Bool { UserDefaults.standard.object(forKey: Self.pushKey) as? Bool ?? true }

    /// Off: removes every scheduled reminder and adds no new ones. On: schedules them again.
    func setPushEnabled(_ isOn: Bool) {
        guard isOn != pushOn else { return }
        UserDefaults.standard.set(isOn, forKey: Self.pushKey)
        Task {
            if isOn { await refreshReminders() } else { await removeAll() }
        }
    }

    // MARK: Helpers

    private func add(id: String, title: String, body: String, components: DateComponents, repeats: Bool) async {
        guard pushOn else { return }                       // Settings -> Push notifications
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = soundOn ? .default : nil          // Settings -> Notification sound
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
