//
//  TutorLeaderboardViewModel.swift
//  StudyVerse
//
//  Branch: feature/tutor-leaderboard
//  Owner: Fatima Hajeeh
//
//  Leaderboard of the students in this tutor's channels: Weekly / Monthly /
//  All Time, with the student count and a class (channel) filter.
//  Firestore: leaderboard/{uid} (name, xp, weeklyXP, monthlyXP, level, streak).
//             channels (Dana's ChannelModel: tutorId, memberIds)
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import Combine

@MainActor
final class TutorLeaderboardViewModel: ObservableObject {
    enum State: Equatable { case loading, loaded, empty, failed(String) }

    @Published var period: LeaderboardPeriod = .weekly { didSet { if period != oldValue { reload() } } }
    @Published var selectedClass = "All students" { didSet { if selectedClass != oldValue { reload() } } }
    @Published private(set) var classOptions = ["All students"]
    @Published private(set) var students: [StudentRank] = []
    @Published private(set) var state: State = .loading

    private let isPreview: Bool
    private var loadTask: Task<Void, Never>?

    init(previewStudents: [StudentRank]? = nil) {
        isPreview = previewStudents != nil
        if let previewStudents {
            students = previewStudents
            state = .loaded
            classOptions = ["All students", "IT8108 Class"]
            selectedClass = "IT8108 Class"
        }
    }

    var podium: [StudentRank] { Array(students.prefix(3)) }
    var rest: [StudentRank] { Array(students.dropFirst(3).prefix(10)) }
    var countText: String { "\(students.count) \(students.count == 1 ? "student" : "students")" }

    private var xpField: String {
        switch period {
        case .weekly:  return "weeklyXP"
        case .monthly: return "monthlyXP"
        case .allTime: return "xp"
        }
    }

    /// Starts a new load and cancels the previous one (fast tab changes can't show old data).
    private func reload() {
        loadTask?.cancel()
        loadTask = Task { await load() }
    }

    func load() async {
        guard !isPreview else { return }
        let requested = period
        let requestedClass = selectedClass
        let field = xpField
        state = .loading
        do {
            // "All students", then one option per channel ("IT8108 · Section A")
            let channels = try await TutorStudents.channels(ofTutor: Auth.auth().currentUser?.uid ?? "")
            let classes = Dictionary(channels.map { channel in
                // Course first, so "Section A" of two courses stays two separate classes.
                ("\(channel.courseCode.isEmpty ? channel.courseName : channel.courseCode) · \(channel.name)",
                 Set(channel.memberIds))
            }, uniquingKeysWith: { $0.union($1) })
            let everyone = Set(channels.flatMap(\.memberIds))
            let documents = try await TutorStudents.leaderboard(of: classes[requestedClass] ?? everyone)
            // a newer tab or class was chosen meanwhile
            guard requested == period, requestedClass == selectedClass, !Task.isCancelled else { return }
            classOptions = ["All students"] + classes.keys.sorted()
            students = documents
                .filter { isCurrent($0, for: requested) }
                .compactMap { StudentRank(document: $0, xpField: field) }
                .filter { $0.xp > 0 }
                .sorted { $0.xp > $1.xp }
            state = students.isEmpty ? .empty : .loaded
        } catch {
            guard requested == period, !Task.isCancelled else { return }
            state = .failed("Couldn't load the leaderboard. Check your connection and try again.")
        }
    }

    /// Weekly / monthly XP only restarts when a student earns XP again, so an old
    /// week's or month's total must not count as this week's or this month's.
    private func isCurrent(_ document: QueryDocumentSnapshot, for period: LeaderboardPeriod) -> Bool {
        let calendar = Calendar.current
        let component: Calendar.Component
        let key: String
        switch period {
        case .allTime: return true
        case .weekly:  component = .weekOfYear; key = "weekStart"
        case .monthly: component = .month;      key = "monthStart"
        }
        guard let start = calendar.dateInterval(of: component, for: .now)?.start,
              let stamp = document[key] as? Timestamp else { return false }
        return abs(stamp.dateValue().timeIntervalSince(start)) < 1
    }
}
