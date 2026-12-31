//
//  ProgressViewModel.swift
//  StudyVerse
//
//  Branch: feature/progress-tracking
//  Owner: Maira Zaman
//
//  Firestore:
//    users/{uid}/progress/summary      -> level, XP, streak
//    users/{uid}/studyLog/{yyyy-MM-dd} -> { date, minutes }
//    users/{uid}/xpTransactions        -> recent activity (see XPTransaction)
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import Combine

struct DayStudy: Identifiable, Equatable {
    let date: Date
    let minutes: Int
    var id: Date { date }
    var letter: String { date.formatted(.dateTime.weekday(.abbreviated)) }   // "Sat", "Sun" (single letters looked the same)
    var hours: Double { Double(minutes) / 60 }
}

struct ActivityItem: Identifiable, Equatable {
    let id = UUID()
    let systemImage: String
    let title: String
    let subtitle: String
    let xp: Int
}

@MainActor
final class ProgressViewModel: ObservableObject {
    enum State: Equatable { case loading, loaded, failed(String) }

    @Published private(set) var state: State = .loading
    @Published private(set) var progress: ProgressModel = .new(for: "")
    @Published private(set) var week: [DayStudy] = []
    @Published private(set) var activity: [ActivityItem] = []
    @Published private(set) var weekXP = 0          // all XP earned since the week began
    @Published var weeklyGoalHours: Double = 8

    private let db = Firestore.firestore()
    private let preview: Bool

    init(previewData: Bool = false) {
        preview = previewData
        if previewData {
            progress = .preview
            weekXP = 160
            let start = Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
            let mins = [60, 90, 30, 90, 60, 60, 0]
            week = mins.enumerated().map { DayStudy(date: Calendar.current.date(byAdding: .day, value: $0.offset, to: start)!, minutes: $0.element) }
            activity = [
                .init(systemImage: "questionmark.circle", title: "Quiz completed", subtitle: "Score 8 / 10 · 12 min", xp: 60),
                .init(systemImage: "doc.text", title: "PDF uploaded", subtitle: "Chapter 3 notes", xp: 20),
                .init(systemImage: "person.2", title: "Group quiz played", subtitle: "Ranked 2nd · 18 min", xp: 80)
            ]
            state = .loaded
        }
    }

    // MARK: Derived values for the cards

    var weekMinutes: Int { week.reduce(0) { $0 + $1.minutes } }
    var weekHoursText: String { "\(weekMinutes / 60)h \(weekMinutes % 60)m" }
    var xpToNextLevel: Int { max(progress.xp.xpForNextLevel - progress.xp.totalXP, 0) }

    /// The streak only still counts if the student was active today or yesterday.
    var currentStreak: Int {
        let streak = progress.streak
        guard streak.current > 0, let last = streak.lastActiveDate else { return 0 }
        let calendar = Calendar.current
        let daysSince = calendar.dateComponents([.day], from: calendar.startOfDay(for: last),
                                                to: calendar.startOfDay(for: .now)).day ?? 0
        return daysSince <= 1 ? streak.current : 0
    }

    /// True for each day of this week that is part of the current streak
    /// (feeds the streak row). With no streak, no day is ticked.
    var streakDays: [(letter: String, done: Bool)] {
        guard currentStreak > 0, let last = progress.streak.lastActiveDate else {
            return week.map { ($0.letter, false) }
        }
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: last)
        let start = calendar.date(byAdding: .day, value: -(currentStreak - 1), to: end) ?? end
        return week.map { ($0.letter, $0.date >= start && $0.date <= end) }
    }

    // MARK: Loading

    func load() async {
        guard !preview, let uid = Auth.auth().currentUser?.uid else { return }
        state = .loading
        do {
            let user = db.collection("users").document(uid)

            let summary = try await user.collection("progress").document("summary").getDocument()
            if let model = try? summary.data(as: ProgressModel.self) { progress = model }

            let start = Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
            let logs = try await user.collection("studyLog")
                .whereField("date", isGreaterThanOrEqualTo: Timestamp(date: start)).getDocuments()
            let minutesByDay = Dictionary(logs.documents.compactMap { doc -> (Date, Int)? in
                guard let ts = doc["date"] as? Timestamp else { return nil }
                return (Calendar.current.startOfDay(for: ts.dateValue()), doc["minutes"] as? Int ?? 0)
            }, uniquingKeysWith: +)
            week = (0..<7).map { offset in
                let day = Calendar.current.date(byAdding: .day, value: offset, to: Calendar.current.startOfDay(for: start))!
                return DayStudy(date: day, minutes: minutesByDay[day] ?? 0)
            }

            let thisWeek = try await user.collection("xpTransactions")
                .whereField("createdAt", isGreaterThanOrEqualTo: Timestamp(date: start)).getDocuments()
            weekXP = thisWeek.documents.reduce(0) { $0 + ($1["amount"] as? Int ?? 0) }

            let tx = try await user.collection("xpTransactions")
                .order(by: "createdAt", descending: true).limit(to: 3).getDocuments()
            activity = tx.documents.compactMap { try? $0.data(as: XPTransaction.self) }.map {
                ActivityItem(systemImage: Self.icon(for: $0.source), title: Self.title(for: $0.source),
                             subtitle: $0.note ?? "", xp: $0.amount)
            }
            state = .loaded
        } catch {
            state = .failed("Couldn't load your progress. Check your connection and try again.")
        }
    }

    private static func icon(for source: XPSource) -> String {
        switch source {
        case .quizCompleted, .quizPerfectScore: return "questionmark.circle"
        case .multiplayerWin:                   return "trophy"
        case .groupPodium:                      return "medal"
        case .studyPlanTaskDone:                return "checklist"
        case .materialStudied:                  return "doc.text"
        case .flashcardsReviewed:               return "rectangle.stack"
        case .dailyLogin:                       return "sun.max"
        }
    }

    private static func title(for source: XPSource) -> String {
        switch source {
        case .quizCompleted:      return "Quiz completed"
        case .quizPerfectScore:   return "Perfect score"
        case .multiplayerWin:     return "Group quiz win"
        case .groupPodium:        return "Group quiz podium"
        case .studyPlanTaskDone:  return "Quest completed"
        case .materialStudied:    return "Material studied"
        case .flashcardsReviewed: return "Flashcards reviewed"
        case .dailyLogin:         return "Daily login"
        }
    }
}
