//
//  QuizRanking.swift
//  QuizTest
//
//  Created by Noori on 25/11/2026.
//

//
//  QuizRanking.swift
//  QuizTest
//

import Foundation

/// One player's place in a group quiz.
struct RankedPlayer: Identifiable {
    enum Medal: Int {
        case gold = 1, silver, bronze
    }

    let name: String
    /// nil = hasn't finished yet
    let result: QuizResultModel?
    /// 1 = first. nil = hasn't finished yet.
    let rank: Int?
    /// true if another player has the same place
    let isTied: Bool

    var id: String { name }
    var hasFinished: Bool { result != nil }
    var points: Int { result?.points ?? 0 }

    /// Gold, silver or bronze for places 1–3 (tied players share a medal).
    var medal: Medal? { rank.flatMap { Medal(rawValue: $0) } }
}

/// Places everyone in a group quiz.
/// Order: most points → most correct → fastest (same rule as `ranksAhead`).
/// Exact ties share a place and the next place is skipped (1, 1, 3, 4).
struct QuizRanking {
    /// One player going into the ranking.
    struct Entry {
        let playerName: String
        let result: QuizResultModel?   // nil = still playing
    }

    /// Finished players first (best to worst), then anyone still playing.
    let players: [RankedPlayer]

    init(entries: [Entry]) {
        let finished = entries
            .filter { $0.result != nil }
            .sorted { a, b in
                guard let resultA = a.result, let resultB = b.result else { return false }
                if resultA.ranksAhead(of: resultB) { return true }
                if resultB.ranksAhead(of: resultA) { return false }
                return a.playerName < b.playerName   // exact tie: keep a steady order
            }

        // Give places. If neither player beats the one before, they share its place.
        var places: [Int] = []
        for index in finished.indices {
            if index > 0,
               let current = finished[index].result,
               let previous = finished[index - 1].result,
               !previous.ranksAhead(of: current) {
                places.append(places[index - 1])
            } else {
                places.append(index + 1)
            }
        }

        let rankedFinished = finished.indices.map { index in
            RankedPlayer(
                name: finished[index].playerName,
                result: finished[index].result,
                rank: places[index],
                isTied: places.filter { $0 == places[index] }.count > 1
            )
        }

        let stillPlaying = entries
            .filter { $0.result == nil }
            .sorted { $0.playerName < $1.playerName }
            .map { RankedPlayer(name: $0.playerName, result: nil, rank: nil, isTied: false) }

        self.players = rankedFinished + stillPlaying
    }

    // MARK: - Group
    var finishedPlayers: [RankedPlayer] { players.filter(\.hasFinished) }
    var finishedCount: Int { finishedPlayers.count }
    var everyoneFinished: Bool { finishedCount == players.count }

    /// Everyone in 1st place (more than one if tied).
    var winners: [RankedPlayer] { finishedPlayers.filter { $0.rank == 1 } }

    /// Places 1–3. Can hold more than 3 players if there are ties.
    var podium: [RankedPlayer] { finishedPlayers.filter { ($0.rank ?? .max) <= 3 } }

    var averagePoints: Int {
        QuizAnalytics.mean(finishedPlayers.map { Double($0.points) }).roundedInt
    }

    // MARK: - One player
    func player(named name: String) -> RankedPlayer? {
        players.first { $0.name == name }
    }

    /// "3rd of 4", "Tied for 1st of 4" or "Still playing"
    func placementText(for name: String) -> String {
        guard let player = player(named: name), let rank = player.rank else { return "Still playing" }
        let place = Self.ordinal(rank)
        return player.isTied
            ? "Tied for \(place) of \(finishedCount)"
            : "\(place) of \(finishedCount)"
    }

    /// Points needed to catch the player just above. nil if already 1st.
    func pointsBehindNext(for name: String) -> Int? {
        guard let me = player(named: name), let myRank = me.rank else { return nil }
        let above = finishedPlayers.filter { ($0.rank ?? .max) < myRank }
        guard let closest = above.last else { return nil }
        return closest.points - me.points
    }

    /// Lead over the player just below. nil if last.
    func pointsAheadOfNext(for name: String) -> Int? {
        guard let me = player(named: name), let myRank = me.rank else { return nil }
        let below = finishedPlayers.filter { ($0.rank ?? 0) > myRank }
        guard let closest = below.first else { return nil }
        return me.points - closest.points
    }

    /// "Better than X% of players" (0–100). 100 if you're the only finisher.
    func percentBeaten(for name: String) -> Int {
        guard let me = player(named: name), let myRank = me.rank else { return 0 }
        let others = finishedCount - 1
        guard others > 0 else { return 100 }
        let beaten = finishedPlayers.filter { ($0.rank ?? 0) > myRank }.count
        return (Double(beaten) / Double(others) * 100).roundedInt
    }

    // MARK: - Helpers
    /// 1 → "1st", 2 → "2nd", 3 → "3rd", 11 → "11th"
    static func ordinal(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: number)) ?? "\(number)"
    }
}

private extension Double {
    var roundedInt: Int { Int(self.rounded()) }
}
