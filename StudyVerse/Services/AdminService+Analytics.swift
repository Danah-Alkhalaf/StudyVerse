//
//  AdminService+Analytics.swift
//  StudyVerse
//
//  Reads every user's progress summary for the admin Performance and
//  User Activity screens (read only, nothing is written here).
//
//  Firestore path (same document Fatima's XPService / ProgressModel use):
//    users/{uid}/progress/summary
//      streak.lastActiveDate   last day the user studied (set by registerActivity)
//      streak.current / longest
//      stats.quizzesCompleted, perfectScores, materialsStudied,
//            tasksCompleted, totalStudyMinutes
//
//  The documents are read one by one (there is no collection-group rule for
//  "progress"), a few at a time. A missing or unreadable document is skipped,
//  so one odd account never hides the others.
//

import Foundation
import FirebaseFirestore
import Observation

// MARK: - Model

/// One user's progress summary, as the admin screens need it.
nonisolated struct AdminUserProgress: Hashable, Sendable {
    let uid: String
    var lastStudyDate: Date?
    var currentStreak = 0
    var longestStreak = 0
    var quizzesCompleted = 0
    var perfectScores = 0
    var materialsStudied = 0
    var tasksCompleted = 0
    var totalStudyMinutes = 0

    init(uid: String, data: [String: Any]) {
        self.uid = uid
        let streak = data["streak"] as? [String: Any] ?? [:]
        lastStudyDate = (streak["lastActiveDate"] as? Timestamp)?.dateValue()
        currentStreak = Self.int(streak["current"])
        longestStreak = Self.int(streak["longest"])
        let stats = data["stats"] as? [String: Any] ?? [:]
        quizzesCompleted = Self.int(stats["quizzesCompleted"])
        perfectScores = Self.int(stats["perfectScores"])
        materialsStudied = Self.int(stats["materialsStudied"])
        tasksCompleted = Self.int(stats["tasksCompleted"])
        totalStudyMinutes = Self.int(stats["totalStudyMinutes"])
    }

    // Firestore numbers can arrive as Int, Int64 or Double
    private static func int(_ value: Any?) -> Int {
        if let value = value as? Int { return value }
        if let value = value as? Int64 { return Int(value) }
        if let value = value as? Double { return Int(value) }
        return 0
    }
}

extension AdminLearningTotals {
    /// Adds up the progress summaries (all-time totals).
    init(progress: [AdminUserProgress]) {
        self.init()
        learners = progress.count
        for item in progress {
            quizzesCompleted += item.quizzesCompleted
            perfectScores += item.perfectScores
            materialsStudied += item.materialsStudied
            tasksCompleted += item.tasksCompleted
            totalStudyMinutes += item.totalStudyMinutes
        }
    }
}

// MARK: - Reading

extension AdminService {
    /// Progress summaries for the given users (uid -> summary). Users without a
    /// readable summary are left out. Throws only when nothing at all could be read
    /// because of a permission or network problem.
    func fetchProgressSummaries(uids: [String]) async throws -> [String: AdminUserProgress] {
        var result: [String: AdminUserProgress] = [:]
        var failures = 0
        var permissionDenied = false
        let chunkSize = 8

        for start in stride(from: 0, to: uids.count, by: chunkSize) {
            let chunk = Array(uids[start..<min(start + chunkSize, uids.count)])
            // each child returns (uid, summary or nil, error code: 0 = none, 1 = other, 2 = permission)
            await withTaskGroup(of: (String, AdminUserProgress?, Int).self) { group in
                for uid in chunk {
                    group.addTask { @MainActor in
                        do {
                            let snapshot = try await Firestore.firestore()
                                .collection("users").document(uid)
                                .collection("progress").document("summary")
                                .getDocument()
                            guard let data = snapshot.data() else { return (uid, nil, 0) }
                            return (uid, AdminUserProgress(uid: uid, data: data), 0)
                        } catch {
                            print("❌ Admin progress read error:", uid, error.localizedDescription)
                            let nsError = error as NSError
                            let denied = nsError.domain == FirestoreErrorDomain
                                && nsError.code == FirestoreErrorCode.permissionDenied.rawValue
                            return (uid, nil, denied ? 2 : 1)
                        }
                    }
                }
                for await (uid, progress, errorCode) in group {
                    if let progress { result[uid] = progress }
                    if errorCode > 0 { failures += 1 }
                    if errorCode == 2 { permissionDenied = true }
                }
            }
        }

        // nothing could be read at all: tell the screen why
        if result.isEmpty, failures > 0 {
            throw permissionDenied ? AdminServiceError.permissionDenied : AdminServiceError.network
        }
        return result
    }
}

// MARK: - Loader used by the Performance and User Activity screens

/// Loads the progress summaries once when a screen opens (and again on Refresh).
@MainActor
@Observable
final class AdminProgressLoader {
    private(set) var progress: [String: AdminUserProgress] = [:]
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?

    var learningTotals: AdminLearningTotals? {
        hasLoaded ? AdminLearningTotals(progress: Array(progress.values)) : nil
    }

    func load(uids: [String]) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        do {
            progress = try await AdminService.shared.fetchProgressSummaries(uids: uids)
            hasLoaded = true
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "Couldn't load study activity."
        }
        isLoading = false
    }
}

// MARK: - Last activity of a user

extension ManagedUser {
    /// The real last activity: the later of
    ///  - users.lastActiveAt (only once ActivityTracker writes it; until then
    ///    lastActiveAt is just the registration date, so it is ignored), and
    ///  - the last study day from the progress summary.
    /// nil when there is no activity recorded yet.
    func lastActivity(progress: AdminUserProgress?) -> Date? {
        let tracked: Date? = lastActiveAt.timeIntervalSince(registeredAt) > 60 ? lastActiveAt : nil
        switch (tracked, progress?.lastStudyDate) {
        case let (a?, b?): return max(a, b)
        case let (a?, nil): return a
        case let (nil, b?): return b
        case (nil, nil): return nil
        }
    }
}
