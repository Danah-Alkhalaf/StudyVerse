//
//  GroupRankingView.swift
//  StudyVerse
//
//  Created by Noori on 12/12/2026.
//
//  The live ranking of a group quiz. It updates as each friend finishes,
//  because GroupStore listens to quizGroups/{id}/results.
//

import SwiftUI

// MARK: - Card (inside the results screen and the lobby)
struct GroupRankingCard: View {
    let groupID: UUID

    @EnvironmentObject private var store: GroupStore
    @EnvironmentObject private var player: PlayerStore

    private var ranking: QuizRanking { store.ranking(for: groupID) }

    /// Bonus for the podium, given once everyone in the round has finished.
    static let podiumBonus: [Int: (xp: Int, coins: Int)] = [1: (30, 15), 2: (20, 10), 3: (10, 5)]

    /// This student's place, once everyone finished (nil while friends are still playing,
    /// or when playing alone: a podium needs at least two players).
    private func podiumPlace(in ranking: QuizRanking) -> Int? {
        guard ranking.everyoneFinished, ranking.players.count >= 2,
              let rank = ranking.player(named: myName)?.rank, Self.podiumBonus[rank] != nil else { return nil }
        return rank
    }

    /// The name this student has in the group (to mark their row as "You").
    private var myName: String {
        store.group(id: groupID)?.name(of: store.userID) ?? player.name
    }

    /// The ranking only has names, so find the player's uid in the group
    /// (nil if two players share a name: they keep their initials).
    private func userID(named name: String) -> String? {
        let matches = store.group(id: groupID)?.members.filter { $0.name == name } ?? []
        return matches.count == 1 ? matches[0].id : nil
    }

    var body: some View {
        let ranking = ranking

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("GROUP RANKING")
                    .scaledFont(size: 13, weight: .bold)
                    .tracking(0.6)
                Spacer()
                Text("\(ranking.finishedCount) of \(ranking.players.count) finished")
                    .scaledFont(size: 13)
                    .foregroundStyle(Theme.muted)
            }

            if ranking.player(named: myName)?.hasFinished == true {
                Text(ranking.placementText(for: myName))
                    .scaledFont(size: 20, weight: .bold)
            }

            VStack(spacing: 8) {
                ForEach(ranking.players) { ranked in
                    RankingRow(player: ranked, isMe: ranked.name == myName,
                               userID: userID(named: ranked.name))
                }
            }

            if let place = podiumPlace(in: ranking), let bonus = Self.podiumBonus[place] {
                Label("\(QuizRanking.ordinal(place)) place bonus: +\(bonus.xp) XP · +\(bonus.coins) coins",
                      systemImage: "medal.fill")
                    .scaledFont(size: 14, weight: .bold)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.yellow, in: Capsule())
                    .foregroundStyle(Color(hex: 0x494381))
            }

            if !ranking.everyoneFinished {
                Label("Updates as your friends finish", systemImage: "dot.radiowaves.left.and.right")
                    .scaledFont(size: 12, weight: .semibold)
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
        .animation(.easeOut(duration: 0.25), value: ranking.finishedCount)
        .onAppear {
            store.listenToResults(of: groupID)
            claimPodiumBonus()
        }
        .onChange(of: ranking.everyoneFinished) { _, _ in claimPodiumBonus() }
    }

    /// Gives the 1st / 2nd / 3rd place bonus once per round. The card shows in the lobby
    /// and on the results screen, so the round is remembered on this phone.
    private func claimPodiumBonus() {
        guard let place = podiumPlace(in: ranking), let bonus = Self.podiumBonus[place],
              let group = store.group(id: groupID) else { return }
        let key = "podiumBonus.\(store.userID).\(groupID.uuidString).\(group.currentRound)"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        player.earnPodiumBonus(place: place, xp: bonus.xp, coins: bonus.coins, groupName: group.name)
    }
}

// MARK: - One player in the ranking
struct RankingRow: View {
    let player: RankedPlayer
    let isMe: Bool
    var userID: String? = nil          // for their saved avatar

    var body: some View {
        HStack(spacing: 12) {
            placeBadge

            SavedAvatarView(userID: userID, size: 36) {
                QuizAvatarView(initials: LobbyView.initials(for: player.name), size: 36,
                               color: isMe ? Theme.yellow : Theme.sky)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(isMe ? "You" : player.name)
                    .scaledFont(size: 15, weight: .semibold)
                    .lineLimit(1)
                if let result = player.result {
                    Text("\(result.correctCount)/\(result.totalQuestions) correct · \(result.percentage)%")
                        .scaledFont(size: 12)
                        .foregroundStyle(Theme.muted)
                } else {
                    Text("Still playing…")
                        .scaledFont(size: 12)
                        .foregroundStyle(Theme.muted)
                }
            }

            Spacer(minLength: 8)

            if player.hasFinished {
                Text("\(player.points)")
                    .scaledFont(size: 16, weight: .bold)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isMe ? Theme.yellow.opacity(0.45) : AppTheme.surface,
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var placeBadge: some View {
        Group {
            if let rank = player.rank {
                Text("\(rank)")
                    .scaledFont(size: 14, weight: .bold)
                    .foregroundStyle(Theme.indigo)
                    .frame(width: 30, height: 30)
                    .background(medalColor, in: Circle())
            } else {
                Image(systemName: "hourglass")
                    .scaledFont(size: 12, weight: .semibold)
                    .foregroundStyle(Theme.muted)
                    .frame(width: 30, height: 30)
                    .background(Theme.disabled, in: Circle())
            }
        }
        .accessibilityLabel(player.rank.map { "Place \($0)" } ?? "Still playing")
    }

    private var medalColor: Color {
        switch player.medal {
        case .gold: return Theme.yellow
        case .silver: return Theme.disabled
        case .bronze: return Color(red: 0.94, green: 0.80, blue: 0.66)
        case nil: return Theme.mint
        }
    }
}

// MARK: - Full screen (from the lobby's "See ranking")
struct GroupRankingView: View {
    let groupID: UUID

    @EnvironmentObject private var store: GroupStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.exitQuizFlow) private var exitQuizFlow

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                QuizScreenHeader(title: store.group(id: groupID)?.name ?? "Ranking")
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                ScrollView {
                    GroupRankingCard(groupID: groupID)
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                        .padding(.bottom, 24)
                }

                Button("Back to Group Quiz") {
                    if let exitQuizFlow { exitQuizFlow() } else { dismiss() }
                }
                .buttonStyle(.primaryAction)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
    }
}

// MARK: - Previews (sample data only shows here, never in the app)
#Preview("Ranking") {
    let quiz = QuizModel.sample
    let group = GroupModel.samples[1]
    let store = GroupStore(groups: [group])
    Task { @MainActor in
        await store.submit(QuizResultModel.sample(for: quiz), groupID: group.id, playerName: "Noor")
    }
    return NavigationStack { GroupRankingView(groupID: group.id) }
        .environmentObject(store)
        .environmentObject(PlayerStore(name: "Noor"))
}
