import Foundation
import Combine

/// The person using the app: name, coins, XP and level.
/// Placeholder until the team's login and coin system (Home page) are connected.
@MainActor
final class PlayerStore: ObservableObject {
    @Published var name: String
    @Published private(set) var coins: Int
    @Published private(set) var xp: Int
    /// Every coin change, newest first.
    @Published private(set) var transactions: [QuizCoinTransaction] = []

    /// Keeps the wallet history from growing forever.
    static let maxTransactions = 100

    /// Everyone starts with 0 coins and 0 XP.
    init(name: String = "You", coins: Int = 0, xp: Int = 0) {
        self.name = name
        self.coins = coins
        self.xp = xp
    }

    var initials: String {
        if name == "You" { return "ME" }
        return name.split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
    }

    /// Current level, title and progress to the next level.
    var level: LevelInfo { XPLevels.info(forXP: xp) }

    /// Takes coins away if there are enough. Returns false (and changes nothing) if not.
    func spend(_ amount: Int, reason: String = "Spent") -> Bool {
        guard amount >= 0, coins >= amount else { return false }
        coins -= amount
        record(-amount, reason: reason)
        return true
    }

    /// Adds XP and coins. Returns how many levels were gained (0 if none).
    @discardableResult
    func earn(xp: Int, coins: Int, reason: String = "Quiz reward") -> Int {
        let levelBefore = XPLevels.level(forXP: self.xp)
        self.xp += max(0, xp)

        let earnedCoins = max(0, coins)
        self.coins += earnedCoins
        if earnedCoins > 0 {
            record(earnedCoins, reason: reason)
        }

        return XPLevels.level(forXP: self.xp) - levelBefore
    }

    private func record(_ amount: Int, reason: String) {
        transactions.insert(QuizCoinTransaction(date: Date(), amount: amount, reason: reason), at: 0)
        if transactions.count > Self.maxTransactions {
            transactions.removeLast(transactions.count - Self.maxTransactions)
        }
    }
}
