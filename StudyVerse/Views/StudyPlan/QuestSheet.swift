//
//  QuestSheet.swift
//  StudyVerse
//
//  Branch: feature/study-plan
//  Owner: Fatima Hajeeh
//
//  Opens when the student taps a quest: they do the work here and the quest
//  ticks itself when they finish.
//   - Summary:    read the lesson's summary (or notes), then "I've read it"
//   - Flashcards: Malak's FlashcardsView, done after 10 cards (or the whole deck)
//   - Mistakes:   the questions they got wrong in their last practice quiz
//   - Quiz:       says where to take it
//

import SwiftUI

struct QuestSheet: View {
    let task: StudyTask
    @ObservedObject var viewModel: StudyPlanViewModel
    @Environment(\.dismiss) private var dismiss

    private var isDone: Bool { viewModel.tasks.first { $0.id == task.id }?.isDone ?? task.isDone }
    private var lesson: LessonModel? { viewModel.lesson(for: task) }

    var body: some View {
        VStack(spacing: 0) {
            header
            switch task.kind {
            case .summary:          summary
            case .flashcards:       flashcards
            case .mistakes:         mistakes
            case .quiz, .groupQuiz: quizInfo
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(AppTheme.surface.ignoresSafeArea())
        .feedbackBanner($viewModel.feedback)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func finish() {
        guard !isDone else { return }
        Task { await viewModel.complete(task) }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(task.title).font(.title3.bold()).foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if isDone {
                    Label("Done", systemImage: "checkmark.circle.fill")
                        .font(.footnote.bold()).foregroundStyle(AppTheme.success)
                } else {
                    Text("\(task.minutes) min · +\(task.xpReward) XP")
                        .font(.footnote).foregroundStyle(AppTheme.textSecondary)
                }
            }
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.subheadline.bold()).foregroundStyle(AppTheme.primary)
                    .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
            }
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 24)
        .padding(.bottom, 12)
    }

    /// Shown when there is nothing to open. The student can still tick the quest.
    private func message(_ icon: String, _ title: String, _ text: String, canTick: Bool = true) -> some View {
        EmptyStateCard(systemImage: icon, title: title, message: text) {
            if canTick && !isDone {
                Button("Mark as done") { finish(); dismiss() }.buttonStyle(PrimaryButtonStyle())
            }
        }
        .padding(.horizontal, AppTheme.screenPadding)
    }

    // MARK: Summary

    @ViewBuilder private var summary: some View {
        if let lesson, lesson.has(.summary) || lesson.has(.notes) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if lesson.has(.summary) {
                        ForEach(lesson.summary) { textCard($0.label.capitalized, $0.text) }
                    } else {
                        ForEach(lesson.notes) { note in
                            textCard(note.heading, note.points.map { "• \($0)" }.joined(separator: "\n"))
                        }
                    }
                    if !isDone {
                        Button("I've read it") {
                            viewModel.saveProgress(of: lesson) {
                                if lesson.has(.summary) { $0.summaryDone = true } else { $0.notesDone = true }
                            }
                            finish()
                            dismiss()
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        } else {
            message("doc.text", "No summary yet", "Open this lesson in Courses and create a summary, or read your PDF.")
        }
    }

    private func textCard(_ heading: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(heading).font(.headline)
            Text(text).font(.subheadline)
        }
        .foregroundStyle(AppTheme.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    // MARK: Flashcards

    @ViewBuilder private var flashcards: some View {
        if let lesson, lesson.has(.flashcards) {
            let goal = min(10, lesson.flashcards.count)
            FlashcardsView(lesson: lesson) { seen in
                viewModel.saveProgress(of: lesson) { $0.flashcardsSeen = max($0.flashcardsSeen, seen) }
                if seen >= goal { finish() }
            }
        } else {
            message("rectangle.stack", "No flashcards yet", "Open this lesson in Courses and create flashcards first.")
        }
    }

    // MARK: Mistakes

    /// The questions answered wrong (or skipped) in the last practice quiz.
    private var wrongQuestions: [PracticeQuestion] {
        guard let quiz = lesson?.quiz, let attempt = lesson?.progress.lastAttempt, attempt.matches(quiz) else { return [] }
        return quiz.questions.filter { attempt.answers[$0.id] != $0.correctIndex }
    }

    @ViewBuilder private var mistakes: some View {
        let questions = wrongQuestions
        if !questions.isEmpty {
            RedoMistakesView(questions: questions, onAllCorrect: finish)
        } else if lesson?.progress.lastAttempt != nil {
            message("checkmark.seal", "No mistakes to redo", "You got everything right in your last practice quiz.")
        } else {
            message("arrow.counterclockwise", "No mistakes yet",
                    "Take the practice quiz for this lesson in Courses. The questions you get wrong will be here.")
        }
    }

    // MARK: Quiz

    private var quizInfo: some View {
        message("questionmark.circle", "Take the quiz",
                task.order == 99 ? "Open this lesson in Courses and take the practice quiz. This quest is ticked when you finish."
                                 : "Open the quiz from your channel or group, then tick this quest.",
                canTick: task.order != 99)
    }
}

// MARK: - Redo mistakes

private struct RedoMistakesView: View {
    let questions: [PracticeQuestion]
    let onAllCorrect: () -> Void

    @State private var solved: Set<String> = []
    @State private var wrongPicks: [String: Set<Int>] = [:]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(solved.count) of \(questions.count) corrected")
                    .font(.footnote.weight(.semibold)).foregroundStyle(AppTheme.textSecondary)
                ForEach(questions) { questionCard($0) }
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private func questionCard(_ question: PracticeQuestion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question.prompt).font(.headline)
            if let code = question.code, !code.isEmpty {
                Text(code).font(.footnote.monospaced())
            }
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                optionButton(question, index: index, option: option)
            }
        }
        .foregroundStyle(AppTheme.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func optionButton(_ question: PracticeQuestion, index: Int, option: String) -> some View {
        let isRight = solved.contains(question.id) && index == question.correctIndex
        let isWrong = wrongPicks[question.id]?.contains(index) ?? false
        return Button { pick(index, for: question) } label: {
            HStack(spacing: 10) {
                Text(option).font(.subheadline).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if isRight { Image(systemName: "checkmark.circle.fill").foregroundStyle(AppTheme.success) }
                if isWrong { Image(systemName: "xmark.circle.fill").foregroundStyle(AppTheme.error) }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize, alignment: .leading)
            .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(solved.contains(question.id) || isWrong)
        .accessibilityValue(isRight ? "Correct" : isWrong ? "Wrong" : "")
    }

    private func pick(_ index: Int, for question: PracticeQuestion) {
        guard index == question.correctIndex else {
            wrongPicks[question.id, default: []].insert(index)
            return
        }
        solved.insert(question.id)
        if solved.count == questions.count { onAllCorrect() }
    }
}
