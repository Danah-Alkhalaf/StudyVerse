//
//  QuizQuestionView.swift
//  StudyVerse
//

import SwiftUI

/// Extra info shown when a tutor assigned the quiz in a channel (screen 12).
struct QuizAssignmentInfo: Hashable {
    var tutorName: String
    var channelName: String
    var dueDate: Date?
}

// MARK: - Sending a finished result somewhere else
/// Also sends the finished result online: to the group's ranking (set by LobbyView)
/// or to the tutor's channel (set by the channel quiz flow).
/// Wrapped in a struct, like `ExitQuizFlowAction`, so it can live in the environment.
struct SubmitQuizResultAction {
    private let action: @MainActor (QuizResultModel) async -> Void

    init(_ action: @escaping @MainActor (QuizResultModel) async -> Void) {
        self.action = action
    }

    @MainActor
    func callAsFunction(_ result: QuizResultModel) async {
        await action(result)
    }
}

extension EnvironmentValues {
    /// nil = the result is only kept on this phone (history, coins and XP).
    @Entry var submitQuizResult: SubmitQuizResultAction? = nil
}

/// Screens 9 and 12: answering quiz questions.
/// Group quizzes: pass `groupID` so the results screen shows the group's ranking.
/// Channel quizzes: pass `assignment` to show the banner, ✕ exit and the deadline.
struct QuizQuestionView: View {
    @StateObject private var viewModel: QuizPlayerViewModel
    @EnvironmentObject private var player: PlayerStore
    @Environment(\.quizHistory) private var history
    @Environment(\.submitQuizResult) private var submitResult
    @Environment(\.dismiss) private var dismiss
    /// The student's own pet (from the Pet Shop). nil in previews → the app's mascot.
    @Environment(CompanionViewModel.self) private var companion: CompanionViewModel?
    @State private var showExitConfirmation = false
    private let assignment: QuizAssignmentInfo?
    private let groupID: UUID?

    init(quiz: QuizModel, assignment: QuizAssignmentInfo? = nil, groupID: UUID? = nil) {
        _viewModel = StateObject(wrappedValue: QuizPlayerViewModel(quiz: quiz, deadline: assignment?.dueDate))
        self.assignment = assignment
        self.groupID = groupID
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if let assignment {
                            AssignmentBanner(info: assignment)
                        }

                        Text("Question \(viewModel.questionNumber) of \(viewModel.totalQuestions)")
                            .scaledFont(size: 14, weight: .semibold)
                            .foregroundStyle(Theme.muted)

                        if let question = viewModel.question {
                            questionCard(question)
                            options(for: question)
                        }

                        hintBubble
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 20)
                }

                bottomButtons
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
        .onAppear {
            // Daily and streak bonuses come from the history *before* this quiz.
            viewModel.bonusXP = { [history] in
                XPRules.bonusItems(previousAttempts: history?.attempts ?? [])
            }
            viewModel.bonusCoins = { [history] in
                CoinRules.bonusItems(previousAttempts: history?.attempts ?? [])
            }
            viewModel.start()
        }
        .onDisappear { viewModel.stop() }
        .onChange(of: viewModel.result) { _, result in
            guard let result else { return }

            // Add the XP and coins earned to the player's real balance.
            player.earn(
                xp: result.xpEarned,
                coins: result.coinsEarned,
                reason: "Quiz: \(result.quizTitle)",
                minutes: max(1, Int((result.totalTime / 60).rounded())),
                isPerfect: result.isPerfect
            )

            // Save it to the student's quiz history.
            history?.add(QuizAttempt(
                quiz: viewModel.quiz,
                result: result,
                mode: assignment == nil ? .group : .channel,
                channelName: assignment?.channelName
            ))

            // Send it online too (group ranking or the tutor's channel), if this flow wants that.
            if let submitResult {
                Task { await submitResult(result) }
            }
        }
        .confirmationDialog("Leave the quiz?", isPresented: $showExitConfirmation, titleVisibility: .visible) {
            // Channel quizzes have one attempt: leaving submits the answers so far,
            // so the attempt is saved for the tutor and the student sees their results.
            Button("Submit and leave", role: .destructive) { viewModel.submitEarly() }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("Your answers so far will be submitted. Questions you haven't answered count as skipped, and you can't take this quiz again.")
        }
        .alert("This quiz has closed", isPresented: $viewModel.quizClosed) {
            Button("See results") { viewModel.showResults() }
        } message: {
            Text("The deadline passed, so your answers so far were submitted. Unanswered questions count as skipped.")
        }
        .navigationDestination(item: $viewModel.result) { result in
            QuizResultsView(
                quiz: viewModel.quiz,
                result: result,
                kind: assignment == nil ? .group : .channel,
                groupID: groupID
            )
        }
    }

    // MARK: - Exit (channel only), progress, timer, avatar
    private var topBar: some View {
        HStack(spacing: 12) {
            if assignment != nil {
                Button {
                    showExitConfirmation = true
                } label: {
                    Image(systemName: "xmark")
                        .scaledFont(size: 15, weight: .bold)
                        .frame(width: 44, height: 44)
                        .background(Theme.mint, in: Circle())
                        .overlay(Circle().stroke(Theme.cardBorder, lineWidth: 1))
                }
                .accessibilityLabel("Exit quiz")
            }

            HStack(spacing: 4) {
                ForEach(0..<viewModel.totalQuestions, id: \.self) { index in
                    Capsule()
                        .fill(index < viewModel.questionNumber ? Theme.indigo : Theme.disabled)
                        .frame(height: 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Question \(viewModel.questionNumber) of \(viewModel.totalQuestions)")

            TimerPill(timer: viewModel.timer)

            if assignment == nil {
                SavedAvatarView(userID: AvatarCache.currentUserID, size: 38) {
                    QuizAvatarView(initials: player.initials, size: 38, color: Theme.yellow)
                }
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

    // MARK: - Answer options
    private func options(for question: QuestionModel) -> some View {
        VStack(spacing: 10) {
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                AnswerRow(
                    letter: question.letter(for: index),
                    text: option,
                    isSelected: viewModel.selectedIndex == index
                ) {
                    viewModel.select(index)
                }
                .disabled(viewModel.isTimeUp)
            }
        }
    }

    // MARK: - The student's pet + speech bubble (hints)
    private var hintBubble: some View {
        HStack(alignment: .bottom, spacing: 10) {
            hintBuddy
            Text(viewModel.bubbleText)
                .scaledFont(size: 14)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    viewModel.hintShown || viewModel.isTimeUp ? Theme.yellow : Theme.mint,
                    in: UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 4,
                                               bottomTrailingRadius: 16, topTrailingRadius: 16,
                                               style: .continuous)
                )
                .animation(.easeOut(duration: 0.2), value: viewModel.hintShown)
                .animation(.easeOut(duration: 0.2), value: viewModel.isTimeUp)
        }
        .padding(.top, 4)
        .accessibilityElement(children: .combine)
    }

    /// The pet the student picked (with its hat and neck item), or the app's mascot
    /// if there's no pet (previews).
    @ViewBuilder
    private var hintBuddy: some View {
        if let companion {
            PetView(pet: companion.pet, size: 68)
                // Picks up a pet the student just changed in My Pet.
                .task { await companion.refreshPet() }
        } else {
            MascotImage(size: 56)
        }
    }

    // MARK: - Hint + Next/Finish
    private var bottomButtons: some View {
        HStack(spacing: 12) {
            Button(viewModel.hintButtonTitle(coins: player.coins)) {
                if viewModel.canUseHint(coins: player.coins),
                   player.spend(viewModel.quiz.hintCost, reason: "Hint · \(viewModel.quiz.title)") {
                    viewModel.showHint()
                }
            }
            .buttonStyle(.hintAction)
            .disabled(!viewModel.canUseHint(coins: player.coins))

            Button(viewModel.isLastQuestion ? (assignment == nil ? "Finish" : "Submit") : "Next") {
                viewModel.next()
            }
            .buttonStyle(.primaryAction)
        }
    }
}

// MARK: - Timer pill (ring + m:ss)
/// Watches the timer on its own, so only this pill redraws every tick, not the whole screen.
/// The color slides from green (full time) through yellow and orange to red (time's up).
struct TimerPill: View {
    @ObservedObject var timer: QuizTimer

    /// Green is hue 0.33, red is hue 0. The hue moves with the time left.
    private var hue: Double { 0.33 * max(0, min(1, timer.progress)) }

    /// Soft tint behind the pill.
    private var background: Color { Color(hue: hue, saturation: 0.22, brightness: 0.98) }

    /// Darker shade of the same color for the ring and the numbers, so they stay readable.
    private var foreground: Color { Color(hue: hue, saturation: 0.9, brightness: 0.5) }

    var body: some View {
        HStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(foreground.opacity(0.25), lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: timer.progress)
                    .stroke(foreground, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 16, height: 16)

            Text(timer.timeText)
                .monospacedDigit()
        }
        .scaledFont(size: 15, weight: .bold)
        .foregroundStyle(foreground)
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(background, in: Capsule())
        .overlay(Capsule().stroke(foreground.opacity(0.2), lineWidth: 1))
        .animation(.linear(duration: 0.25), value: timer.progress)
        .sensoryFeedback(.warning, trigger: timer.isFinished) { _, finished in finished }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Timer")
        .accessibilityValue(timer.isFinished ? "Time's up" : "\(timer.remaining) seconds left")
    }
}

// MARK: - "Assigned by…" banner (channel quizzes)
struct AssignmentBanner: View {
    let info: QuizAssignmentInfo

    var body: some View {
        HStack(spacing: 12) {
            Text(initials)
                .scaledFont(size: 13, weight: .bold)
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Theme.indigo, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text("Assigned by \(info.tutorName) · \(info.channelName)")
                    .scaledFont(size: 14, weight: .semibold)
                if let due = info.dueDate {
                    Text("Due \(due.formatted(.dateTime.month(.abbreviated).day().hour().minute()))")
                        .scaledFont(size: 12)
                        .foregroundStyle(Theme.muted)
                }
            }
            Spacer(minLength: 0)
        }
        .card(padding: 12)
        .accessibilityElement(children: .combine)
    }

    /// "Ms. Layla" → "ML"
    private var initials: String {
        PersonName.withoutTitle(info.tutorName)
            .replacingOccurrences(of: ".", with: "")
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
    }
}

// MARK: - One answer option
struct AnswerRow: View {
    let letter: String
    let text: String
    let isSelected: Bool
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
            }
            .foregroundStyle(isSelected ? .white : Theme.indigo)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background(isSelected ? Theme.indigo : Theme.mint,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? Theme.indigo : Theme.cardBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(letter), \(text)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Previews (sample data only shows here, never in the app)
#Preview("Group quiz") {
    NavigationStack { QuizQuestionView(quiz: QuizModel.sample) }
        .environmentObject(PlayerStore(coins: 20))
}

#Preview("Channel quiz") {
    NavigationStack {
        QuizQuestionView(
            quiz: QuizModel.sample,
            assignment: QuizAssignmentInfo(
                tutorName: "Ms. Layla",
                channelName: "Biology channel",
                dueDate: QuizModel.sample.endDate
            )
        )
    }
    .environmentObject(PlayerStore(coins: 20))
}

#Preview("Closes in 20 seconds") {
    NavigationStack {
        QuizQuestionView(
            quiz: QuizModel.sample,
            assignment: QuizAssignmentInfo(
                tutorName: "Ms. Layla",
                channelName: "Biology channel",
                dueDate: Date().addingTimeInterval(20)
            )
        )
    }
    .environmentObject(PlayerStore(coins: 20))
}

#Preview("No coins") {
    NavigationStack { QuizQuestionView(quiz: QuizModel.sample) }
        .environmentObject(PlayerStore())
}

#Preview("Timer: 12 seconds") {
    let timer = QuizTimer(duration: 12)
    timer.start()
    return TimerPill(timer: timer)
        .padding()
}
