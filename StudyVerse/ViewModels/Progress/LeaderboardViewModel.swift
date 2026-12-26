//
//  LeaderboardViewModel.swift
//  StudyVerse
//
//  Branch: feature/leaderboard
//  Owner: Fatima Hajeeh
//
//  Firestore: leaderboard/{uid} with fields name, xp, weeklyXP, monthlyXP.
//  (Connecting it to live XP updates is the 29 Nov task.)
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import Combine

@MainActor
final class LeaderboardViewModel: ObservableObject {
    enum State: Equatable { case loading, loaded, empty, failed(String) }

    @Published var period: LeaderboardPeriod = .weekly { didSet { Task { await load() } } }
    @Published private(set) var entries: [LeaderboardEntry] = []
    @Published private(set) var state: State = .loading
    @Published private(set) var myRank: Int?
    @Published private(set) var myXP: Int = 0

    private let db = Firestore.firestore()
    private let preview: Bool

    init(previewEntries: [LeaderboardEntry]? = nil) {
        if let previewEntries {
            preview = true
            entries = previewEntries
            state = .loaded
            myRank = 12
            myXP = 1300
        } else {
            preview = false
        }
    }

    var podium: [LeaderboardEntry] { Array(entries.prefix(3)) }
    var rest: [LeaderboardEntry] { Array(entries.dropFirst(3).prefix(7)) }

    private var xpField: String {
        switch period {
        case .weekly:  return "weeklyXP"
        case .monthly: return "monthlyXP"
        case .allTime: return "xp"
        }
    }

    func load() async {
        guard !preview else { return }
        let requested = period
        let field = xpField
        state = .loading
        do {
            let snapshot = try await db.collection("leaderboard")
                .order(by: field, descending: true).limit(to: 200).getDocuments()
            guard requested == period else { return }          // a newer tab was chosen

            let all: [LeaderboardEntry] = snapshot.documents.compactMap { doc in
                guard isCurrent(doc, for: requested), let name = doc["name"] as? String else { return nil }
                let xp = doc[field] as? Int ?? 0
                return xp > 0 ? LeaderboardEntry(id: doc.documentID, name: name, xp: xp) : nil
            }
            entries = Array(all.prefix(10))
            await loadMyRank(in: all, field: field, period: requested)
            state = entries.isEmpty ? .empty : .loaded
        } catch {
            guard requested == period else { return }
            state = .failed("Couldn't load the leaderboard. Check your connection and try again.")
        }
    }

    private func loadMyRank(in all: [LeaderboardEntry], field: String, period: LeaderboardPeriod) async {
        myRank = nil; myXP = 0                                  // the "You" row hides without a rank
        guard let uid = Auth.auth().currentUser?.uid else { return }
        if let index = all.firstIndex(where: { $0.id == uid }) {
            myRank = index + 1
            myXP = all[index].xp
            return
        }
        guard period == .allTime else { return }                // no XP yet this week / month
        do {
            let me = try await db.collection("leaderboard").document(uid).getDocument()
            guard me.exists else { return }
            myXP = me[field] as? Int ?? 0
            let ahead = try await db.collection("leaderboard")
                .whereField(field, isGreaterThan: myXP).count.getAggregation(source: .server)
            myRank = Int(truncating: ahead.count) + 1
        } catch {
            myRank = nil
        }
    }

    /// Weekly / monthly XP only restarts when a student earns again, so skip old totals.
    private func isCurrent(_ document: QueryDocumentSnapshot, for period: LeaderboardPeriod) -> Bool {
        let component: Calendar.Component
        let key: String
        switch period {
        case .allTime: return true
        case .weekly:  component = .weekOfYear; key = "weekStart"
        case .monthly: component = .month;      key = "monthStart"
        }
        guard let start = Calendar.current.dateInterval(of: component, for: .now)?.start,
              let stamp = document[key] as? Timestamp else { return false }
        return abs(stamp.dateValue().timeIntervalSince(start)) < 1
    }
}
