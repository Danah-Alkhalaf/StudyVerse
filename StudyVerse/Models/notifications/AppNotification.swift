//
//  AppNotification.swift
//  StudyVerse
//
//  Branch: feature/notifications
//  Owner: Fatima Hajeeh
//
//  Firestore: users/{uid}/notifications/{id}
//

import Foundation
import FirebaseFirestore

enum AppNotificationKind: String, Codable {
    case quizReminder, taskReminder, streakAlert, weeklySummary
    case chat                       // a new message (written by the chat feature, shown to tutors)
    case groupInvite                // a friend invited you to a group quiz (Lobby → Invite)
    case unknown                    // any other kind: the notification still shows instead of disappearing

    /// Never fails: an unrecognised kind string becomes `.unknown` ("message" counts as chat).
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = raw == "message" ? .chat : (AppNotificationKind(rawValue: raw) ?? .unknown)
    }

    var systemImage: String {
        switch self {
        case .quizReminder: return "doc.text"
        case .taskReminder: return "checklist"
        case .streakAlert:  return "flame"
        case .weeklySummary: return "chart.bar"
        case .chat:         return "bubble.left"
        case .groupInvite:  return "person.3"
        case .unknown:      return "bell"
        }
    }

    /// Small label on tutor notification cards.
    var chipText: String {
        switch self {
        case .quizReminder:  return "Quiz"
        case .taskReminder:  return "Task"
        case .streakAlert:   return "Streak"
        case .weeklySummary: return "Summary"
        case .chat:          return "Chat"
        case .groupInvite:   return "Group quiz"
        case .unknown:       return "Notification"
        }
    }
}

/// Everything the reminder / quiz overview screens show about a teacher's quiz.
struct QuizReminder: Codable, Equatable {
    var quizId: String? = nil
    var title: String
    var tutorName: String
    var dueDate: Date
    var questionCount: Int
    var minutes: Int
    var attempts: Int = 1
    var message: String = ""

    /// Stable key used for local notification identifiers.
    var key: String { quizId ?? title.lowercased().replacingOccurrences(of: " ", with: "-") }
    var isPastDue: Bool { dueDate <= .now }

    var dueText: String {
        let interval = dueDate.timeIntervalSinceNow
        guard interval > 0 else { return "Past due" }
        let days = Int(interval / 86_400)
        let hours = Int(interval.truncatingRemainder(dividingBy: 86_400) / 3_600)
        let minutes = Int(interval.truncatingRemainder(dividingBy: 3_600) / 60)
        if days > 0 { return "Due in \(days) \(days == 1 ? "day" : "days") \(hours) \(hours == 1 ? "hour" : "hours")" }
        if hours > 0 { return "Due in \(hours) \(hours == 1 ? "hour" : "hours") \(minutes) min" }
        return "Due in \(max(minutes, 1)) min"
    }
}

struct AppNotification: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var kind: AppNotificationKind
    var title: String
    var body: String
    var createdAt: Date = Date()
    var isRead: Bool = false
    var quiz: QuizReminder? = nil          // only for quizReminder
    var channelId: String? = nil           // tapping opens this channel (new material)

    /// A tutor can date a notification for when the material opens: it stays hidden until then.
    /// (5 minutes of slack, because phone clocks differ a little.)
    static func isDue(_ createdAt: Date) -> Bool { createdAt <= Date().addingTimeInterval(300) }

    var timeAgo: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: createdAt, relativeTo: .now)
    }
}

// MARK: - Sample data (previews only)

extension QuizReminder {
    static let sample = QuizReminder(
        title: "Chapter 3 Quiz", tutorName: "Mr. Ahmed",
        dueDate: Date().addingTimeInterval(2 * 86_400 + 4 * 3_600),
        questionCount: 10, minutes: 20, attempts: 1,
        message: "Please complete the quiz before the deadline. It covers prime numbers, factors and multiples.")
}

extension AppNotification {
    static let samples: [AppNotification] = [
        .init(id: "1", kind: .quizReminder, title: "Quiz reminder from Mr. Ahmed",
              body: "Chapter 3 Quiz is due in 2 days.", createdAt: Date().addingTimeInterval(-600),
              isRead: false, quiz: .sample),
        .init(id: "2", kind: .streakAlert, title: "Streak at risk",
              body: "Study today to keep your 7-day streak.", createdAt: Date().addingTimeInterval(-10_800), isRead: false),
        .init(id: "3", kind: .taskReminder, title: "Time to study",
              body: "You still have 1 quest left today.", createdAt: Date().addingTimeInterval(-86_400), isRead: true)
    ]
}
