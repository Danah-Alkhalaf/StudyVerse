//
//  PracticeResultsView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Results of a practice quiz: score, XP, and every question with the
//  student's answer, plus the correct answer for the ones they got wrong.
//

import SwiftUI

struct PracticeResultsView: View {
    let viewModel: PracticeQuizViewModel
    let xpMessage: String?
    var title = "Results"
    var subtitle: String? = nil         // e.g. "Your attempt on 12 Dec"
    var doneTitle = "Back to lesson"
    var onRetry: () -> Void
    var onDone: () -> Void

    private let letters = ["A", "B", "C", "D", "E", "F"]

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: title)
            if let subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.bottom, 8)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    scoreCard
                    CourseSectionTitle(text: "Your answers")
                    ForEach(Array(viewModel.quiz.questions.enumerated()), id: \.offset) { i, question in
                        answerCard(i, question)
                    }
                    PrimaryButton(title: "Try again", action: onRetry)
                    SecondaryButton(title: doneTitle, action: onDone)
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 24)
            }
        }
    }

    private var scoreCard: some View {
        VStack(spacing: 8) {
            if viewModel.timedOut {
                Label("Time's up", systemImage: "timer")
                    .font(.footnote.bold())
                    .foregroundStyle(AppTheme.error)
            }
            Text("\(viewModel.scorePercent)%")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
            Text("\(viewModel.correctCount) of \(viewModel.questionCount) correct")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
            HStack(spacing: 8) {
                if let xpMessage { CourseInfoChip(text: xpMessage, style: .yellow) }
                if viewModel.hintsUsed > 0 {
                    CourseInfoChip(text: "\(viewModel.hintsUsed) hint\(viewModel.hintsUsed == 1 ? "" : "s") used")
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func answerCard(_ i: Int, _ question: PracticeQuestion) -> some View {
        let answer = viewModel.answer(at: i)
        let correct = viewModel.isCorrect(i)

        return VStack(alignment: .leading, spacing: 8) {
            Text("Question \(i + 1)")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.textSecondary)
            Text(question.prompt)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
            if let code = question.code, !code.isEmpty {
                Text(code)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CourseColors.codeFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if let answer {
                Label("Your answer: \(letters[answer]): \(question.options[answer])",
                      systemImage: correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(correct ? AppTheme.success : AppTheme.error)
            } else {
                Label("No answer", systemImage: "minus.circle")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            if !correct {
                Label("Correct answer: \(letters[question.correctIndex]): \(question.options[question.correctIndex])",
                      systemImage: "checkmark.circle")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.success)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
