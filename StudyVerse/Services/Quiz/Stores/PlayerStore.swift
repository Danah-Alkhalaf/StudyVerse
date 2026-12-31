//
//  PlayerStore.swift
//  StudyVerse
//
//  Created by Noori on 22/11/2026.
//

import Foundation
import Combine
import FirebaseAuth
import FirebaseFirestore

/// The person playing quizzes: name, coins, XP and level.
///
/// In the app, call `connectToAccount()` so coins and XP come from the student's
/// real progress (users/{uid}/progress/summary):
///  - hints take coins from their real balance
///  - quiz rewards go through XPService, the app's one place for XP and coins
/// Previews and tests skip that and just keep the numbers in memory.
@MainActor
final class PlayerStore: ObservableObject {
    @Published var name: String
    @Published private(set) var coins: Int
    @Published private(set) var xp: Int
    /// Every coin change made in the quiz screens, newest first.
    @Published private(set) var transactions: [QuizCoinTransaction] = []

    /// Keeps the wallet history from growing forever.
    static let maxTransactions = 100

    /// True while coins and XP are read from (and saved to) the student's account.
    private(set) var isConnected = false
    private var listener: ListenerRegistration?

    /// Starts with 0 coins and 0 XP until `connectToAccount()` loads the real numbers.
    init(name: String = "You", coins: Int = 0, xp: Int = 0) {
        self.name = name
        self.coins = coins
        self.xp = xp
    }

    var initials: String {
        if name == "You" { return "ME" }
        return PersonName.withoutTitle(name).split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
    }

    /// Current level, title and progress to the next level.
    var level: LevelInfo { XPLevels.info(forXP: xp) }

    // MARK: - Account

    /// Loads the student's real coins and XP and keeps them up to date.
    /// Does nothing if no one is signed in.
    func connectToAccount() {
        guard listener == nil, let uid = Auth.auth().currentUser?.uid else { return }
        isConnected = true

        listener = Self.progressRef(for: uid).addSnapshotListener { [weak self] snapshot, _ in
            guard let snapshot, snapshot.exists,
                  let progress = try? snapshot.data(as: ProgressModel.self) else { return }
            let balance = progress.coins.balance
            let totalXP = progress.xp.totalXP
            Task { @MainActor [weak self] in
                self?.coins = balance
                self?.xp = totalXP
            }
        }
    }

    /// Stops listening (e.g. when the tab goes away).
    func disconnect() {
        listener?.remove()
        listener = nil
        isConnected = false
    }

    // MARK: - Coins and XP

    /// Takes coins away if there are enough. Returns false (and changes nothing) if not.
    func spend(_ amount: Int, reason: String = "Spent") -> Bool {
        guard amount >= 0, coins >= amount else { return false }
        coins -= amount
        record(-amount, reason: reason)

        if isConnected, amount > 0 {
            Task { await saveSpending(amount) }
        }
        return true
    }

    /// Adds XP and coins. Returns how many levels were gained (0 if none).
    /// When connected, the reward is saved through XPService (which also updates
    /// the streak and the leaderboard, and shows the Level Up screen).
    @discardableResult
    func earn(xp: Int, coins: Int, reason: String = "Quiz reward",
              minutes: Int = 0, isPerfect: Bool = false) -> Int {
        let earnedXP = max(0, xp)
        let earnedCoins = max(0, coins)

        let levelBefore = XPLevels.level(forXP: self.xp)
        self.xp += earnedXP
        self.coins += earnedCoins
        if earnedCoins > 0 {
            record(earnedCoins, reason: reason)
        }

        if isConnected {
            Task {
                _ = try? await XPService.shared.award(
                    isPerfect ? .quizPerfectScore : .quizCompleted,
                    xp: earnedXP,
                    coins: earnedCoins,
                    note: reason,
                    minutes: minutes
                )
            }
        }

        return XPLevels.level(forXP: self.xp) - levelBefore
    }

    /// Bonus for finishing 1st, 2nd or 3rd in a group quiz (GroupRankingCard gives it once).
    /// 1st place also counts as a group quiz win for the profile badges.
    func earnPodiumBonus(place: Int, xp: Int, coins: Int, groupName: String) {
        let reason = "\(QuizRanking.ordinal(place)) place · \(groupName)"
        self.xp += max(0, xp)
        self.coins += max(0, coins)
        if coins > 0 { record(coins, reason: reason) }

        guard isConnected else { return }
        Task {
            _ = try? await XPService.shared.award(
                place == 1 ? .multiplayerWin : .groupPodium,
                xp: xp,
                coins: coins,
                note: reason
            )
        }
    }

    // MARK: - Private

    private func record(_ amount: Int, reason: String) {
        transactions.insert(QuizCoinTransaction(date: Date(), amount: amount, reason: reason), at: 0)
        if transactions.count > Self.maxTransactions {
            transactions.removeLast(transactions.count - Self.maxTransactions)
        }
    }

    private static func progressRef(for uid: String) -> DocumentReference {
        Firestore.firestore()
            .collection("users").document(uid)
            .collection("progress").document("summary")
    }

    /// Takes the coins off the student's saved balance.
    /// If it fails, the listener puts the real balance back on screen.
    private func saveSpending(_ amount: Int) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let ref = Self.progressRef(for: uid)

        _ = try? await Firestore.firestore().runTransaction { transaction, errorPointer -> Any? in
            do {
                let snapshot = try transaction.getDocument(ref)
                var progress = try snapshot.data(as: ProgressModel.self)
                try progress.coins.spend(amount)
                transaction.setData(try Firestore.Encoder().encode(progress), forDocument: ref)
                return nil
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
    }
}
