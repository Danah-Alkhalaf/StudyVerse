//
//  PracticeQuizView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  The lesson's practice quiz: one question at a time, a timer for the whole
//  quiz, mascot hints (each costs 10 XP and crosses out a wrong option), and
//  "Check answer". When the last question is done or the timer runs out,
//  the results screen opens, progress is saved and XP is awarded.
//

import SwiftUI

struct PracticeQuizView: View {
    @Environment(CoursesStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let lessonId: String

    @State private var viewModel: PracticeQuizViewModel?
    @State private var xpMessage: String?

    var body: some View {
        Group {
            if let viewModel {
                if viewModel.isFinished {
                    PracticeResultsView(viewModel: viewModel, xpMessage: xpMessage,
                                        onRetry: restart, onDone: { dismiss() })
                } else {
                    QuizPlayContent(viewModel: viewModel, onClose: { dismiss() })
                        .task(id: ObjectIdentifier(viewModel)) {
                            // The timer: one tick a second until the quiz ends.
                            while !Task.isCancelled && !viewModel.isFinished {
                                try? await Task.sleep(for: .seconds(1))
                                if !Task.isCancelled { viewModel.tick() }
                            }
                        }
                }
            } else {
                ProgressView().tint(AppTheme.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .studyverseBackground()
        .hidesFloatingTabBar()
        .onAppear { if viewModel == nil { restart() } }
        .onChange(of: viewModel?.isFinished ?? false) { _, finished in
            if finished { saveResult() }
        }
    }

    private func restart() {
        guard let lesson = store.lesson(id: lessonId), let quiz = lesson.quiz, !quiz.questions.isEmpty else { return }
        xpMessage = nil
        viewModel = PracticeQuizViewModel(quiz: quiz, lessonTitle: lesson.title)
    }

    private func saveResult() {
        guard let viewModel else { return }
        let answered = viewModel.answeredCount
        let score = viewModel.scorePercent
        var attempt = viewModel.makeAttempt()
        attempt.xpEarned = 0                               // filled in below, once the XP is really added
        store.updateProgress(of: lessonId) { progress in
            progress.quizAnswered = max(progress.quizAnswered, answered)
            progress.bestScore = max(progress.bestScore ?? 0, score)
            progress.lastAttempt = attempt                 // kept for "Review last attempt"
        }

        // A retry only gives the improvement over the best attempt (QuizRewardService).
        let finishedAt = attempt.finishedAt
        Task {
            do {
                let reward = try await QuizRewardService.shared.reward(viewModel, note: "Practice quiz: \(viewModel.lessonTitle)")
                store.updateProgress(of: lessonId) { progress in
                    if progress.lastAttempt?.finishedAt == finishedAt { progress.lastAttempt?.xpEarned = reward.xp }
                }
                if self.viewModel === viewModel { xpMessage = reward.message }
            } catch {
                if self.viewModel === viewModel { xpMessage = "Couldn't add your XP" }
            }
        }
    }
}

// MARK: - Playing (also used by SharedQuizView, for quizzes shared in chat)

struct QuizPlayContent: View {
    let viewModel: PracticeQuizViewModel
    var onClose: () -> Void

    /// The student's own pet from My Pet (shared by the tabs). nil in previews → the app's mascot.
    @Environment(CompanionViewModel.self) private var companion: CompanionViewModel?

    /// The pet explains hints and the timer once, the first time this
    /// student starts a practice quiz (remembered on this device).
    @State private var showsFirstTimeTip = !UserDefaults.standard.bool(forKey: QuizPlayContent.tipKey)
    private static var tipKey: String { "practiceQuizTipSeen.\(CurrentUser.id)" }

    private let letters = ["A", "B", "C", "D", "E", "F"]

    var body: some View {
        VStack(spacing: 0) {
            topBar
            progressSegments
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    questionCard
                    ForEach(Array(viewModel.question.options.enumerated()), id: \.offset) { i, option in
                        optionRow(i, option)
                    }
                    if viewModel.isChecked { feedback }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 12)
            }

            VStack(spacing: 10) {
                if !viewModel.isChecked { mascot }
                if viewModel.showsPickError {
                    Label("Pick an answer before checking.", systemImage: "exclamationmark.circle")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppTheme.error)
                        .frame(maxWidth: .infinity)
                        .padding(10)
                        .overlay(Capsule().strokeBorder(AppTheme.error.opacity(0.6)))
                }
                bottomButton
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 12)
        }
        .task { await companion?.refreshPet() }     // picks up a pet just changed in My Pet
    }

    // MARK: Top

    private var topBar: some View {
        HStack {
            HeaderCircleButton(systemImage: "chevron.left", label: "Leave quiz", action: onClose)
            Spacer()
            VStack(spacing: 2) {
                Text("Practice Quiz · \(viewModel.lessonTitle)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
                Text("Question \(viewModel.index + 1) of \(viewModel.questionCount)")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
            }
            Spacer()
            Label(viewModel.timerText, systemImage: "timer")
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(viewModel.remainingSeconds <= 30 ? AppTheme.error : AppTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(AppTheme.surface.opacity(0.85), in: Capsule())
                .accessibilityLabel("Time left \(viewModel.remainingSeconds / 60) minutes \(viewModel.remainingSeconds % 60) seconds")
        }
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 25)
        .padding(.bottom, 12)
    }

    private var progressSegments: some View {
        HStack(spacing: 4) {
            ForEach(0..<viewModel.questionCount, id: \.self) { i in
                Capsule()
                    .fill(i <= viewModel.index ? AppTheme.primary : AppTheme.card)
                    .frame(height: 5)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Question

    private var questionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if viewModel.question.difficulty != .unrated {
                    CourseInfoChip(text: viewModel.question.difficulty.label,
                                   style: viewModel.hintsShownHere > 0 ? .dark : .plain)
                }
                if viewModel.hintsShownHere > 0 {
                    CourseInfoChip(text: "Hint \(viewModel.hintsShownHere) used · −\(viewModel.hintsShownHere * PracticeQuiz.hintCost) XP")
                }
            }

            Text(viewModel.question.prompt)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            if let code = viewModel.question.code, !code.isEmpty {
                Text(code)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CourseColors.codeFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func optionRow(_ i: Int, _ text: String) -> some View {
        let isSelected = viewModel.selected == i
        let isRuledOut = viewModel.ruledOut.contains(i)
        let isCorrect = i == viewModel.question.correctIndex
        let showCorrect = viewModel.isChecked && isCorrect
        let showWrong = viewModel.isChecked && isSelected && !isCorrect

        let border: Color = showCorrect ? AppTheme.success
            : showWrong ? AppTheme.error
            : isSelected ? AppTheme.primary : .clear

        return Button { viewModel.select(i) } label: {
            HStack(spacing: 12) {
                Text(letters[min(i, letters.count - 1)])
                    .font(.caption.bold())
                    .foregroundStyle(isSelected ? Color.white : AppTheme.textPrimary)
                    .frame(width: 28, height: 28)
                    .background(isSelected ? AppTheme.primary : AppTheme.surface.opacity(0.9), in: Circle())
                Text(text)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .strikethrough(isRuledOut)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if isRuledOut {
                    Text("Ruled out").font(.caption).foregroundStyle(AppTheme.textSecondary)
                } else if showCorrect {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(AppTheme.success)
                } else if showWrong {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(AppTheme.error)
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 50)
            .background(isSelected || isRuledOut ? AppTheme.surface.opacity(0.9) : AppTheme.card,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isRuledOut ? AppTheme.textSecondary.opacity(0.5) : border,
                                  style: StrokeStyle(lineWidth: 1.5, dash: isRuledOut ? [5, 4] : []))
            }
            .opacity(isRuledOut ? 0.6 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isChecked || isRuledOut)
        .accessibilityLabel("\(letters[min(i, letters.count - 1)]): \(text)\(isRuledOut ? ", ruled out" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var feedback: some View {
        let correct = viewModel.selected == viewModel.question.correctIndex
        let answer = viewModel.question.options[viewModel.question.correctIndex]
        return Label(correct ? "Correct!" : "Not quite. The answer is \(letters[viewModel.question.correctIndex]): \(answer).",
                     systemImage: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(correct ? AppTheme.success : AppTheme.error)
    }

    // MARK: Mascot & hints

    @ViewBuilder
    private var mascot: some View {
        let question = viewModel.question
        if showsFirstTimeTip {
            mascotRow {
                VStack(alignment: .leading, spacing: 8) {
                    Text("FIRST QUIZ? QUICK TIP")
                        .font(.caption2.bold())
                        .tracking(0.6)
                    Text("I can give you hints, but each one costs \(PracticeQuiz.hintCost) XP. The quiz ends when the timer runs out, so keep an eye on it. Good luck!")
                        .font(.footnote)
                    bubbleButton("Got it", filled: true) {
                        UserDefaults.standard.set(true, forKey: Self.tipKey)
                        withAnimation { showsFirstTimeTip = false }
                    }
                }
            }
        } else if viewModel.isHintPanelOpen, viewModel.hintsShownHere > 0 {
            let hint = question.hints[viewModel.hintsShownHere - 1]
            mascotRow {
                VStack(alignment: .leading, spacing: 8) {
                    Text("HINT \(viewModel.hintsShownHere) OF \(question.hints.count)")
                        .font(.caption2.bold())
                        .tracking(0.6)
                    Text(hint.text).font(.footnote)
                    HStack(spacing: 8) {
                        if viewModel.hasMoreHints {
                            bubbleButton("Next hint · −\(PracticeQuiz.hintCost) XP", filled: true) { viewModel.showHint() }
                        }
                        bubbleButton("Hide", filled: false) { viewModel.isHintPanelOpen = false }
                    }
                }
            }
        } else if question.difficulty == .easy && viewModel.hintsShownHere == 0 {
            mascotRow(plain: true) {
                Text("Easy one. I'll nap until you need me.").font(.footnote)
            }
        } else if viewModel.hasMoreHints && !viewModel.mascotDismissed {
            mascotRow {
                VStack(alignment: .leading, spacing: 8) {
                    Text(viewModel.hintsShownHere == 0 ? "Hmm, this one is tricky. Want a hint?" : "Want another hint?")
                        .font(.footnote)
                    HStack(spacing: 8) {
                        bubbleButton("Show hint · −\(PracticeQuiz.hintCost) XP", filled: true) { viewModel.showHint() }
                        bubbleButton("I got this", filled: false) { viewModel.mascotDismissed = true }
                    }
                }
            }
        }
    }

    /// The pet the student picked, with its colour, hat and neck item.
    @ViewBuilder
    private var quizPet: some View {
        if let companion {
            PetView(pet: companion.pet, size: 64)
                .accessibilityHidden(true)          // decoration, like the mascot was
        } else {
            MascotImage(size: 52)
        }
    }

    private func mascotRow<Content: View>(plain: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            quizPet
            content()
                .foregroundStyle(plain ? AppTheme.textPrimary : Color.white)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(plain ? AppTheme.card : AppTheme.primary,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func bubbleButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(filled ? AppTheme.primary : Color.white)
                .padding(.horizontal, 12)
                .frame(minHeight: 32)
                .background(filled ? Color.white : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: Bottom

    @ViewBuilder
    private var bottomButton: some View {
        if viewModel.isChecked {
            PrimaryButton(title: viewModel.isLastQuestion ? "See results" : "Next question") { viewModel.next() }
        } else {
            PrimaryButton(title: viewModel.selected == nil ? "Select an answer" : "Check answer") { viewModel.check() }
                .opacity(viewModel.selected == nil ? 0.55 : 1)
        }
    }
}
