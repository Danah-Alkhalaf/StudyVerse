//
//  LiveQuizView.swift
//  StudyVerse
//
//  Created by Noori on 25/12/2026.
//
//  Live mode for group quizzes (the host turns it on):
//   1. everyone gets the same question at the same time, with the same timer
//   2. players lock in an answer and see "2 of 3 answered"
//   3. when time's up (or everyone answered) the right answer is shown on every
//      phone, with the scores so far
//   4. a few seconds later everyone moves to the next question
//  At the end each player gets the normal results screen with the group ranking.
//
//  The host's phone moves the game along; the other phones follow the group in Firestore.
//

import SwiftUI

struct LiveQuizView: View {
    let groupID: UUID

    @StateObject private var viewModel: LiveQuizViewModel
    @EnvironmentObject private var store: GroupStore
    @EnvironmentObject private var player: PlayerStore
    @Environment(\.quizHistory) private var history
    @Environment(\.exitQuizFlow) private var exitQuizFlow
    @Environment(\.dismiss) private var dismiss

    /// The host's "next question" countdown during the reveal.
    @State private var advanceTask: Task<Void, Never>?
    @State private var showResult: QuizResultModel?
    /// "Leave the quiz?" confirmation.
    @State private var showLeaveConfirmation = false
    /// True once this player tapped Leave (so their own leaving isn't read as "the host left").
    @State private var isLeaving = false
    /// The host left mid-game, so the group was removed: the quiz is over for everyone.
    @State private var hostEnded = false

    /// How long the right answer and the scores stay on screen.
    static let revealSeconds: UInt64 = 5

    init(groupID: UUID, quiz: QuizModel) {
        self.groupID = groupID
        _viewModel = StateObject(wrappedValue: LiveQuizViewModel(quiz: quiz))
    }

    private var group: GroupModel? { store.group(id: groupID) }
    private var isHost: Bool { group.map { store.isHost(of: $0) } ?? false }

    /// Everyone's progress in this round.
    private var progress: [LivePlayerProgress] { store.currentLiveProgress(in: groupID) }

    /// How many players locked an answer for the current question.
    private var answeredCount: Int {
        let members = Set(group?.memberIDs ?? [])
        return progress.filter { members.contains($0.playerID) && $0.answeredQuestion >= viewModel.index }.count
    }

    private var memberCount: Int { group?.memberCount ?? 1 }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Question \(viewModel.questionNumber) of \(viewModel.totalQuestions)")
                                .scaledFont(size: 14, weight: .semibold)
                                .foregroundStyle(Theme.muted)
                            Spacer()
                            Label("\(answeredCount) of \(memberCount) answered", systemImage: "person.2.fill")
                                .scaledFont(size: 13, weight: .semibold)
                                .foregroundStyle(Theme.muted)
                                .contentTransition(.numericText())
                        }

                        if let question = viewModel.question {
                            questionCard(question)
                            options(for: question)
                        }

                        if viewModel.phase == .reveal {
                            revealCard
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 20)
                    .animation(.easeOut(duration: 0.25), value: viewModel.phase)
                }

                bottomBar
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
        .onAppear(perform: setUp)
        .onDisappear {
            viewModel.stop()
            advanceTask?.cancel()
            advanceTask = nil
        }
        // Follow the host: new question, reveal, end of the game.
        .onChange(of: group) { _, newGroup in
            if let newGroup {
                viewModel.sync(with: newGroup)
            } else if !isLeaving, showResult == nil {
                // The group was deleted: the host left, so the quiz ends for the players.
                viewModel.stop()
                advanceTask?.cancel()
                hostEnded = true
            }
        }
        // Host: everyone answered early → show the answer now.
        .onChange(of: answeredCount) { _, count in
            if isHost, viewModel.phase == .answering, count >= memberCount {
                Task { await store.revealLiveAnswer(groupID: groupID) }
            }
        }
        // Host: after the reveal, move everyone on.
        .onChange(of: viewModel.phase) { _, phase in
            if isHost, phase == .reveal { scheduleNextQuestion() }
        }
        .onChange(of: viewModel.result) { _, result in
            guard let result else { return }
            save(result)
            showResult = result
        }
        .confirmationDialog("Leave the quiz?", isPresented: $showLeaveConfirmation, titleVisibility: .visible) {
            Button(isHost ? "End quiz for everyone" : "Leave quiz", role: .destructive) { leave() }
            Button("Keep playing", role: .cancel) {}
        } message: {
            Text(isHost
                 ? "You're the host. If you leave, the quiz ends for everyone and the group is removed."
                 : "You'll leave the group. Your answers in this game won't be saved.")
        }
        .alert("The quiz has ended", isPresented: $hostEnded) {
            Button("OK") { exit() }
        } message: {
            Text("The host left the group, so this live quiz is over.")
        }
        .navigationDestination(item: $showResult) { result in
            QuizResultsView(quiz: viewModel.quiz, result: result, kind: .group, groupID: groupID)
        }
    }

    // MARK: - Progress, live chip, timer, avatar
    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                showLeaveConfirmation = true
            } label: {
                Image(systemName: "xmark")
                    .scaledFont(size: 15, weight: .bold)
                    .frame(width: 44, height: 44)
                    .background(Theme.mint, in: Circle())
                    .overlay(Circle().stroke(Theme.cardBorder, lineWidth: 1))
            }
            .accessibilityLabel("Leave quiz")

            HStack(spacing: 4) {
                ForEach(0..<viewModel.totalQuestions, id: \.self) { index in
                    Capsule()
                        .fill(index < viewModel.questionNumber ? Theme.indigo : Theme.disabled)
                        .frame(height: 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Question \(viewModel.questionNumber) of \(viewModel.totalQuestions)")

            Label("Live", systemImage: "dot.radiowaves.left.and.right")
                .scaledFont(size: 12, weight: .bold)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(Theme.yellow, in: Capsule())
                .foregroundStyle(Color(hex: 0x494381))

            TimerPill(timer: viewModel.timer)

            SavedAvatarView(userID: store.userID, size: 38) {
                QuizAvatarView(initials: player.initials, size: 38, color: Theme.yellow)
            }
        }
    }

    // MARK: - Question card
    private func questionCard(_ question: QuestionModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let source = question.sourceMaterial, !source.isEmpty {
                Text("From: \(source)")
                    .scaledFont(size: 12, weight: .semibold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            Text(question.text)
                .scaledFont(size: 21, weight: .bold)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 18)
    }

    // MARK: - Answer options (show right/wrong during the reveal)
    private func options(for question: QuestionModel) -> some View {
        VStack(spacing: 10) {
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                LiveAnswerRow(
                    letter: question.letter(for: index),
                    text: option,
                    state: state(of: index, in: question)
                ) {
                    viewModel.select(index)
                }
                .disabled(!viewModel.canAnswer)
            }
        }
    }

    private func state(of option: Int, in question: QuestionModel) -> LiveAnswerRow.Look {
        if viewModel.phase == .reveal {
            if option == question.correctAnswerIndex { return .correct }
            if option == viewModel.currentRecord?.selectedIndex { return .wrong }
            return .faded
        }
        if option == viewModel.selectedIndex { return viewModel.isLocked ? .locked : .selected }
        return viewModel.isLocked ? .faded : .normal
    }

    // MARK: - Reveal: how you did + scores so far
    private var revealCard: some View {
        let isCorrect = viewModel.currentRecord?.isCorrect ?? false
        let answered = viewModel.currentRecord?.wasAnswered ?? false
        let ranked = progress.sorted { $0.points > $1.points }

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: isCorrect ? "checkmark.circle.fill" : (answered ? "xmark.circle.fill" : "clock.fill"))
                    .scaledFont(size: 22, weight: .semibold)
                    .foregroundStyle(isCorrect ? LiveColors.correct : LiveColors.wrong)
                Text(isCorrect ? "Correct!" : (answered ? "Not this time" : "No answer"))
                    .scaledFont(size: 19, weight: .bold)
                Spacer()
                Text("+\(viewModel.lastPoints)")
                    .scaledFont(size: 17, weight: .bold)
                    .monospacedDigit()
            }

            Text("SCORES SO FAR")
                .scaledFont(size: 12, weight: .bold)
                .tracking(0.6)
                .foregroundStyle(Theme.muted)

            VStack(spacing: 6) {
                ForEach(Array(ranked.prefix(6).enumerated()), id: \.element.id) { place, entry in
                    HStack(spacing: 10) {
                        Text("\(place + 1)")
                            .scaledFont(size: 13, weight: .bold)
                            .frame(width: 26, height: 26)
                            .background(place == 0 ? Theme.yellow : Theme.mint, in: Circle())
                            .foregroundStyle(Color(hex: 0x494381))
                        Text(entry.playerID == store.userID ? "You" : entry.playerName)
                            .scaledFont(size: 15, weight: .semibold)
                            .lineLimit(1)
                        Spacer()
                        Text("\(entry.points)")
                            .scaledFont(size: 15, weight: .bold)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(entry.playerID == store.userID ? Theme.yellow.opacity(0.45) : AppTheme.surface,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Lock in / waiting / next
    @ViewBuilder
    private var bottomBar: some View {
        switch viewModel.phase {
        case .answering:
            if viewModel.isLocked {
                Button("Locked in · waiting for others…") {}
                    .buttonStyle(.primaryAction)
                    .disabled(true)
            } else {
                Button("Lock in answer") { lockIn() }
                    .buttonStyle(.primaryAction)
                    .disabled(viewModel.selectedIndex == nil)
            }
        case .reveal:
            if isHost {
                Button(viewModel.isLastQuestion ? "See results" : "Next question") {
                    advanceTask?.cancel()
                    Task { await store.nextLiveQuestion(groupID: groupID) }
                }
                .buttonStyle(.primaryAction)
            } else {
                Button(viewModel.isLastQuestion ? "Results coming up…" : "Next question coming up…") {}
                    .buttonStyle(.primaryAction)
                    .disabled(true)
            }
        case .finished:
            ProgressView().tint(Theme.indigo)
        }
    }

    // MARK: - Helpers

    private func setUp() {
        store.listenToLive(of: groupID)
        store.listenToResults(of: groupID)

        // Daily and streak bonuses come from the history *before* this quiz.
        viewModel.bonusXP = { [history] in
            XPRules.bonusItems(previousAttempts: history?.attempts ?? [])
        }
        viewModel.bonusCoins = { [history] in
            CoinRules.bonusItems(previousAttempts: history?.attempts ?? [])
        }
        // Tell everyone this player answered (for "2 of 3 answered" and the scores).
        viewModel.onAnswer = { [store, player, groupID] questionIndex, points, isCorrect in
            Task {
                await store.sendLiveProgress(groupID: groupID, playerName: player.name,
                                             answeredQuestion: questionIndex, points: points,
                                             lastCorrect: isCorrect)
            }
        }
        // Host: time's up → show the answer on every phone.
        viewModel.onTimeUp = { [store, groupID] in
            guard let group = store.group(id: groupID), store.isHost(of: group) else { return }
            Task { await store.revealLiveAnswer(groupID: groupID) }
        }

        if let group { viewModel.sync(with: group) }
    }

    private func lockIn() {
        viewModel.lockAnswer()
    }

    /// Leave button: a player leaves the group; the host's leaving removes the group,
    /// which ends the quiz on every other phone (see the onChange of `group`).
    private func leave() {
        isLeaving = true
        viewModel.stop()
        advanceTask?.cancel()
        advanceTask = nil
        Task {
            await store.leave(groupID: groupID)
            exit()
        }
    }

    /// Back out of the whole group quiz (to where it was opened from).
    private func exit() {
        if let exitQuizFlow { exitQuizFlow() } else { dismiss() }
    }

    /// Host: after a few seconds of showing the answer, move to the next question.
    private func scheduleNextQuestion() {
        advanceTask?.cancel()
        advanceTask = Task {
            try? await Task.sleep(nanoseconds: Self.revealSeconds * 1_000_000_000)
            guard !Task.isCancelled else { return }
            await store.nextLiveQuestion(groupID: groupID)
        }
    }

    /// Same as own-pace quizzes: real XP/coins, quiz history, and the group's ranking.
    private func save(_ result: QuizResultModel) {
        player.earn(xp: result.xpEarned, coins: result.coinsEarned, reason: "Quiz: \(result.quizTitle)",
                    minutes: max(1, Int((result.totalTime / 60).rounded())), isPerfect: result.isPerfect)
        history?.add(QuizAttempt(quiz: viewModel.quiz, result: result, mode: .group, channelName: nil))
        Task { await store.submit(result, groupID: groupID, playerName: player.name) }
    }
}

// MARK: - Colors for right / wrong
private enum LiveColors {
    static var correct: Color { Color(light: "#1F8045", dark: "#6FD49A") }
    static var wrong: Color { Color(light: "#B3261E", dark: "#FF8A80") }
}

// MARK: - One answer option in live mode
struct LiveAnswerRow: View {
    enum Look {
        case normal, selected, locked, correct, wrong, faded
    }

    let letter: String
    let text: String
    let state: Look
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                Text(letter)
                    .scaledFont(size: 13, weight: .bold)
                    .foregroundStyle(Theme.indigo)
                    .frame(width: 30, height: 30)
                    .background(AppTheme.surface, in: Circle())
                Text(text)
                    .scaledFont(size: 16, weight: .semibold)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if let icon {
                    Image(systemName: icon)
                        .scaledFont(size: 18, weight: .semibold)
                }
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(border, lineWidth: state == .correct || state == .wrong ? 2 : 1)
            )
            .opacity(state == .faded ? 0.5 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.2), value: state)
        .accessibilityLabel("\(letter), \(text)")
        .accessibilityValue(accessibilityState)
    }

    private var icon: String? {
        switch state {
        case .locked: return "lock.fill"
        case .correct: return "checkmark.circle.fill"
        case .wrong: return "xmark.circle.fill"
        default: return nil
        }
    }

    private var foreground: Color {
        switch state {
        case .selected, .locked: return .white
        case .correct: return LiveColors.correct
        case .wrong: return LiveColors.wrong
        default: return Theme.indigo
        }
    }

    private var background: Color {
        switch state {
        case .selected, .locked: return Theme.indigo
        default: return Theme.mint
        }
    }

    private var border: Color {
        switch state {
        case .selected, .locked: return Theme.indigo
        case .correct: return LiveColors.correct
        case .wrong: return LiveColors.wrong
        default: return Theme.cardBorder
        }
    }

    private var accessibilityState: String {
        switch state {
        case .selected: return "Selected"
        case .locked: return "Locked in"
        case .correct: return "Correct answer"
        case .wrong: return "Your answer, wrong"
        default: return ""
        }
    }
}

// MARK: - "Live mode" switch (Create Group and Play again)
/// No background or border, so it looks like the other sections on the screen:
/// bold title like "Group name", grey line under it, switch on the right.
struct LiveModeToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Live mode")
                    .scaledFont(size: 18, weight: .bold)
                    .foregroundStyle(Theme.indigo)
                Text(isOn
                     ? "Everyone answers the same question at the same time, then sees the answer and the scores together."
                     : "Off: everyone plays at their own pace after you start.")
                    .scaledFont(size: 14)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Theme.indigo)
    }
}

// MARK: - Previews (sample data only shows here, never in the app)
#Preview("Live question") {
    var group = GroupModel.samples[1]
    group.isLive = true
    group.status = .playing
    group.liveQuestion = 0
    group.livePhase = .answering
    group.questionStartedAt = Date()
    let quiz = group.quiz ?? QuizModel.sample
    return NavigationStack { LiveQuizView(groupID: group.id, quiz: quiz) }
        .environmentObject(GroupStore(groups: [group]))
        .environmentObject(PlayerStore(name: "Noor"))
}
