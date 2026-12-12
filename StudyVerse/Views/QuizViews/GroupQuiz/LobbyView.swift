//
//  LobbyView.swift
//  StudyVerse
//
//  Created by Noori on 22/11/2026.
//

import SwiftUI

/// Screen 8: the waiting room before a group quiz starts.
/// Members show up live on every phone. When the host taps Start, everyone's quiz opens.
struct LobbyView: View {
    let groupID: UUID

    @EnvironmentObject private var store: GroupStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerStore
    @Environment(\.dismiss) private var dismiss

    @State private var showLeaveConfirmation = false
    @State private var startQuiz = false
    @State private var showRanking = false
    @State private var isStarting = false
    @State private var startError: String?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    /// Always the latest version of the group (live from Firestore).
    private var group: GroupModel? { store.group(id: groupID) }

    /// The copy saved in the group, or the library's copy for older groups.
    private var quiz: QuizModel? {
        if let quiz = group?.quiz { return quiz }
        guard let quizID = group?.quizID else { return nil }
        return library.quizzes.first { $0.id == quizID }
    }

    private var isHost: Bool { group.map { store.isHost(of: $0) } ?? false }
    private var hasFinished: Bool { store.myResult(in: groupID) != nil }

    var body: some View {
        ZStack {
            AppBackground()

            if let group {
                lobby(for: group)
            } else {
                closedMessage
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
        .onAppear { store.listenToResults(of: groupID) }
        // The host just tapped Start: open the quiz on this phone too.
        // (Opening a group that already started shows "Play now" instead.)
        .onChange(of: group?.status) { oldStatus, newStatus in
            if oldStatus == .waiting, newStatus == .playing, !hasFinished, !startQuiz, quiz != nil {
                startQuiz = true
            }
        }
        .confirmationDialog(
            isHost ? "Close this group?" : "Leave this group?",
            isPresented: $showLeaveConfirmation,
            titleVisibility: .visible
        ) {
            Button(isHost ? "Close group" : "Leave group", role: .destructive) {
                Task {
                    await store.leave(groupID: groupID)
                    dismiss()
                }
            }
            Button("Stay", role: .cancel) {}
        } message: {
            Text(isHost
                 ? "You're the host, so the group will close for everyone."
                 : "You can join again with the invite code before the quiz starts.")
        }
        .alert("Couldn't start the quiz", isPresented: Binding(
            get: { startError != nil },
            set: { if !$0 { startError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(startError ?? "")
        }
        .navigationDestination(isPresented: $startQuiz) {
            if let quiz {
                QuizQuestionView(quiz: quiz, groupID: groupID)
                    // When the quiz ends, send the result to the group's ranking.
                    .environment(\.submitQuizResult, SubmitQuizResultAction { [store, player, groupID] result in
                        await store.submit(result, groupID: groupID, playerName: player.name)
                    })
            }
        }
        .navigationDestination(isPresented: $showRanking) {
            GroupRankingView(groupID: groupID)
        }
    }

    // MARK: - Lobby
    private func lobby(for group: GroupModel) -> some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, 20)
                .padding(.top, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    titleBlock(for: group)
                    playersCard(for: group)
                    quizCard
                    if group.hasStarted {
                        GroupRankingCard(groupID: groupID)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 24)
            }

            startButton(for: group)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
        }
    }

    // MARK: - Leave + title
    private var topBar: some View {
        HStack {
            Button {
                showLeaveConfirmation = true
            } label: {
                Label("Leave", systemImage: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Theme.mint, in: Capsule())
                    .overlay(Capsule().stroke(Theme.cardBorder, lineWidth: 1))
            }
            .accessibilityLabel(isHost ? "Close group" : "Leave group")

            Spacer()

            Text("Lobby")
                .font(.system(size: 18, weight: .bold))

            Spacer()

            // Balances the Leave button so the title stays centered.
            Color.clear.frame(width: 96, height: 44)
        }
    }

    // MARK: - Group name, code, member count
    private func titleBlock(for group: GroupModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(group.name)
                .font(.system(size: 26, weight: .bold))

            HStack(spacing: 8) {
                InfoChip(systemImage: "number", text: group.inviteCode)
                    .accessibilityLabel("Invite code \(group.inviteCode.map(String.init).joined(separator: " "))")
                InfoChip(systemImage: "person.2.fill",
                         text: "\(group.memberCount)/\(group.maxMembers)")
                    .accessibilityLabel("\(group.memberCount) of \(group.maxMembers) players")
                if group.hasStarted {
                    InfoChip(systemImage: "play.fill", text: "Started", highlighted: true)
                } else if isHost {
                    InfoChip(systemImage: "crown.fill", text: "You're the host", highlighted: true)
                }
            }
        }
    }

    // MARK: - Players grid (3 × 2)
    private func playersCard(for group: GroupModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("PLAYERS")
                    .font(.system(size: 13, weight: .bold))
                    .tracking(0.6)
                Spacer()
                if !group.hasStarted {
                    Label("Live", systemImage: "dot.radiowaves.left.and.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
            }

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(0..<group.maxMembers, id: \.self) { slot in
                    if group.members.indices.contains(slot) {
                        let member = group.members[slot]
                        let isMe = member.id == store.userID
                        PlayerSlot(
                            name: isMe ? "You" : member.name,
                            initials: isMe ? player.initials : Self.initials(for: member.name),
                            isHost: group.isHost(member.id),
                            isMe: isMe
                        )
                    } else {
                        WaitingSlot()
                    }
                }
            }
            .animation(.easeOut(duration: 0.2), value: group.memberIDs)
        }
        .card(padding: 18)
    }

    // MARK: - Which quiz
    @ViewBuilder
    private var quizCard: some View {
        if let quiz {
            HStack(spacing: 14) {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 20))
                    .frame(width: 46, height: 46)
                    .background(Theme.sky, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(quiz.title)
                        .font(.system(size: 17, weight: .bold))
                    Text("\(quiz.questionCount) questions · \(quiz.secondsPerQuestion) sec each")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            .card(padding: 14)
            .accessibilityElement(children: .combine)
        } else {
            Text("This group's quiz isn't available anymore.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
        }
    }

    // MARK: - Start (host) / Waiting / Play / Ranking
    @ViewBuilder
    private func startButton(for group: GroupModel) -> some View {
        if group.hasStarted {
            if hasFinished {
                Button("See ranking") { showRanking = true }
                    .buttonStyle(.primaryAction)
            } else {
                Button("Play now") { startQuiz = true }
                    .buttonStyle(.primaryAction)
                    .disabled(quiz == nil)
            }
        } else if isHost {
            Button(isStarting ? "Starting…" : "Start quiz") { start() }
                .buttonStyle(.primaryAction)
                .disabled(quiz == nil || quiz?.questionCount == 0 || isStarting)
        } else {
            Button("Waiting for the host…") {}
                .buttonStyle(.primaryAction)
                .disabled(true)
        }
    }

    // MARK: - Group was closed
    private var closedMessage: some View {
        VStack(spacing: 16) {
            MascotImage(size: 96)
            Text("This group has closed")
                .font(.system(size: 22, weight: .bold))
            Text("The host closed it, so it isn't available anymore.")
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Button("Back to Group Quiz") { dismiss() }
                .buttonStyle(.primaryAction)
                .padding(.top, 8)
        }
        .padding(.horizontal, 32)
    }

    // MARK: - Helpers
    /// Tells every phone to start. The status change then opens the quiz here too.
    private func start() {
        isStarting = true
        Task {
            do {
                try await store.start(groupID: groupID)
            } catch {
                startError = error.localizedDescription
            }
            isStarting = false
        }
    }

    /// "Sara Ahmed" → "SA"
    static func initials(for name: String) -> String {
        name.split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
    }
}

// MARK: - Small chip (code, members, host)
struct InfoChip: View {
    let systemImage: String
    let text: String
    var highlighted = false

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(highlighted ? Theme.yellow : Theme.mint, in: Capsule())
            .overlay(Capsule().stroke(highlighted ? Color.clear : Theme.cardBorder, lineWidth: 1))
    }
}

// MARK: - A player who joined
struct PlayerSlot: View {
    let name: String
    let initials: String
    let isHost: Bool
    let isMe: Bool

    var body: some View {
        VStack(spacing: 6) {
            QuizAvatarView(initials: initials, size: 56, color: isMe ? Theme.yellow : Theme.sky)
                .overlay(alignment: .topTrailing) {
                    if isHost {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.indigo)
                            .frame(width: 22, height: 22)
                            .background(Theme.yellow, in: Circle())
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                            .offset(x: 4, y: -4)
                    }
                }
            Text(name)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isHost ? "\(name), host" : name)
    }
}

// MARK: - An empty spot
struct WaitingSlot: View {
    var body: some View {
        VStack(spacing: 6) {
            Circle()
                .strokeBorder(Theme.cardBorder, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .frame(width: 56, height: 56)
                .overlay(
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                )
            Text("Waiting…")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Empty spot")
    }
}

// MARK: - Previews (sample data only shows here, never in the app)
#Preview("Host") {
    let group = GroupModel.samples[1]   // "preview-user" is the host
    return NavigationStack { LobbyView(groupID: group.id) }
        .environmentObject(GroupStore(groups: [group]))
        .environmentObject(LibraryStore())
        .environmentObject(PlayerStore(name: "Noor"))
}

#Preview("Player") {
    let group = GroupModel.samples[0]   // someone else is the host
    return NavigationStack { LobbyView(groupID: group.id) }
        .environmentObject(GroupStore(groups: [group]))
        .environmentObject(LibraryStore())
        .environmentObject(PlayerStore(name: "Noor"))
}

#Preview("Closed") {
    NavigationStack { LobbyView(groupID: UUID()) }
        .environmentObject(GroupStore())
        .environmentObject(LibraryStore())
        .environmentObject(PlayerStore(name: "Noor"))
}
