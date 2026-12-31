//
//  XPService.swift
//  StudyVerse
//
//  Branch: feature/xp-service
//  Owner: Fatima Hajeeh
//
//  ONE place that gives XP. Every screen (study plan, quizzes, group quizzes,
//  flashcards...) calls this, so the rules stay the same everywhere:
//
//      try await XPService.shared.award(.quizCompleted)
//      try await XPService.shared.award(.quizCompleted, xp: 80, note: "Chapter 3 Quiz")
//
//  In one safe transaction it:
//   1. adds XP and recalculates the level (users/{uid}/progress/summary)
//   2. adds coins (+ a level-up bonus) and updates the daily streak
//   3. updates the leaderboard (leaderboard/{uid}: xp, weeklyXP, monthlyXP)
//  Afterwards it logs the XP, cancels today's streak alert, and posts
//  `.studentLeveledUp` so the Level Up screen can appear.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

extension Notification.Name {
    /// Posted when a student reaches a new level. userInfo["level"] is the new level (Int).
    static let studentLeveledUp = Notification.Name("studentLeveledUp")
}

enum XPServiceError: LocalizedError {
    case notSignedIn, alreadyDone
    var errorDescription: String? {
        switch self {
        case .notSignedIn: return "Please sign in again."
        case .alreadyDone: return "This quest is already completed."
        }
    }
}

@MainActor
final class XPService {
    static let shared = XPService()
    private let db = Firestore.firestore()
    private init() {}

    /// Coins that normally go with each XP source.
    private func defaultCoins(for source: XPSource) -> Int {
        switch source {
        case .quizCompleted:     return CoinSource.quizCompleted.defaultAmount
        case .quizPerfectScore:  return CoinSource.quizPerfectScore.defaultAmount
        case .multiplayerWin:    return CoinSource.multiplayerWin.defaultAmount
        case .studyPlanTaskDone: return CoinSource.studyPlanTaskDone.defaultAmount
        case .materialStudied, .flashcardsReviewed, .dailyLogin, .groupPodium: return 0
        }
    }

    @discardableResult
    func award(_ source: XPSource, xp: Int? = nil, coins: Int? = nil, note: String? = nil,
               minutes: Int = 0, completing quest: DocumentReference? = nil) async throws -> XPGainResult {
        guard let user = Auth.auth().currentUser else { throw XPServiceError.notSignedIn }
        let uid = user.uid
        let name = (user.displayName?.isEmpty == false) ? user.displayName! : "Student"
        let xpAmount = max(xp ?? source.defaultAmount, 0)
        let coinAmount = max(coins ?? defaultCoins(for: source), 0)

        let cal = Calendar.current
        let weekStart = cal.dateInterval(of: .weekOfYear, for: .now)?.start ?? cal.startOfDay(for: .now)
        let monthStart = cal.dateInterval(of: .month, for: .now)?.start ?? cal.startOfDay(for: .now)

        let progressRef = db.collection("users").document(uid).collection("progress").document("summary")
        let boardRef = db.collection("leaderboard").document(uid)

        let result = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                // All reads first, then all writes (Firestore transaction rule).
                let progressSnap = try transaction.getDocument(progressRef)
                let boardSnap = try transaction.getDocument(boardRef)
                // A quest is marked done in the same transaction as its reward, so it can
                // never be rewarded twice, or marked done without the reward.
                if let quest {
                    let questSnap = try transaction.getDocument(quest)
                    if questSnap.data()?["isDone"] as? Bool == true { return "alreadyDone" }
                }

                // 1 + 2: XP, level, coins, streak
                // If saved progress can't be read, fail instead of overwriting it with zeros.
                var model = try progressSnap.exists
                    ? progressSnap.data(as: ProgressModel.self)
                    : ProgressModel.new(for: uid)
                let gain = model.awardXP(source, amount: xpAmount)
                var coinsToAdd = coinAmount
                if gain.didLevelUp { coinsToAdd += CoinSource.levelUp.defaultAmount }
                if coinsToAdd > 0 { try model.coins.earn(coinsToAdd) }
                model.registerActivity()
                if quest != nil { model.stats.tasksCompleted += 1 }
                // Counters for the profile badges and the admin analytics
                switch source {
                case .quizCompleted:
                    model.stats.quizzesCompleted += 1
                case .quizPerfectScore:
                    model.stats.quizzesCompleted += 1
                    model.stats.perfectScores += 1
                case .multiplayerWin:
                    // A bonus on top of the quiz, which was already counted as completed.
                    model.stats.multiplayerWins += 1
                case .materialStudied, .flashcardsReviewed:
                    model.stats.materialsStudied += 1
                case .studyPlanTaskDone, .dailyLogin, .groupPodium:
                    break
                }
                model.stats.totalStudyMinutes += max(minutes, 0)
                transaction.setData(try Firestore.Encoder().encode(model), forDocument: progressRef)

                // 3: leaderboard (weekly / monthly totals restart when a new week / month begins)
                let old = boardSnap.data() ?? [:]
                func sameMoment(_ stored: Any?, _ date: Date) -> Bool {
                    guard let stamp = stored as? Timestamp else { return false }
                    return abs(stamp.dateValue().timeIntervalSince(date)) < 1
                }
                let weekly = (sameMoment(old["weekStart"], weekStart) ? (old["weeklyXP"] as? Int ?? 0) : 0) + gain.amount
                let monthly = (sameMoment(old["monthStart"], monthStart) ? (old["monthlyXP"] as? Int ?? 0) : 0) + gain.amount

                transaction.setData([
                    "name": name,
                    "xp": model.xp.totalXP,
                    "level": model.xp.level,
                    "streak": model.streak.current,
                    "weeklyXP": weekly,
                    "monthlyXP": monthly,
                    "weekStart": Timestamp(date: weekStart),
                    "monthStart": Timestamp(date: monthStart),
                    "updatedAt": FieldValue.serverTimestamp()
                ], forDocument: boardRef, merge: true)
                if let quest { transaction.updateData(["isDone": true], forDocument: quest) }

                return gain
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }

        if result as? String == "alreadyDone" { throw XPServiceError.alreadyDone }
        let gain = (result as? XPGainResult) ?? XPGainResult(amount: xpAmount, oldLevel: 1, newLevel: 1)

        // Best-effort extras: a failure here must not undo the XP the student already earned.
        _ = try? await db.collection("users").document(uid).collection("xpTransactions")
            .addDocument(data: Firestore.Encoder().encode(XPTransaction(source: source, amount: gain.amount, note: note)))
        if minutes > 0 { await logStudy(minutes: minutes, uid: uid) }
        // They studied today: move the streak alert to tomorrow.
        NotificationService.shared.cancelStreakAlert()
        Task { await NotificationService.shared.refreshReminders() }
        if gain.didLevelUp {
            NotificationCenter.default.post(name: .studentLeveledUp, object: nil, userInfo: ["level": gain.newLevel])
        }
        return gain
    }

    /// Adds study time to users/{uid}/studyLog/{yyyy-MM-dd} (the Progress chart reads it).
    private func logStudy(minutes: Int, uid: String) async {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        do {
            try await db.collection("users").document(uid).collection("studyLog")
                .document(formatter.string(from: .now))
                .setData(["date": Timestamp(date: Calendar.current.startOfDay(for: .now)),
                          "minutes": FieldValue.increment(Int64(minutes))], merge: true)
        } catch {
            print("❌ Study log:", error.localizedDescription)
        }
    }
}
