//
//  GeneratedQuizView.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 18/12/2026.
//


//
//  GeneratedQuizView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf (Sprint 3)
//
//  Tutor only: the quiz Gemini generated from a PDF.
//  - Quiz settings: number of questions and difficulty (Easy / Mixed / Hard),
//    then "Generate New Quiz" to make a new one from the same PDF.
//  - The questions with the correct answer ticked, a hint and the source.
//  - Edit mode (isEditing) to change questions, options and correct answers.
//  Students never see this screen (it shows the answers); they play the
//  assigned quiz through the quiz team's screens.
//

import SwiftUI

struct GeneratedQuizView: View {
    @Binding var questions: [QuestionModel]
    var isEditing = false
    @Binding var questionCount: Int
    @Binding var level: AIService.QuizLevel
    /// Called by "Generate New Quiz". nil hides the settings card.
    var onGenerate: (() -> Void)? = nil

    @State private var showsAnswers = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CourseInfoChip(text: "AI generated · \(questions.count) question\(questions.count == 1 ? "" : "s")", style: .yellow)
                Spacer()
                if isEditing {
                    CourseInfoChip(text: "Editing", style: .dark)
                } else if !questions.isEmpty {
                    Toggle("Answers", isOn: $showsAnswers)
                        .toggleStyle(.button)
                        .font(.caption.weight(.bold))
                        .tint(AppTheme.primary)
                        .accessibilityHint("Shows or hides the correct answers")
                }
            }

            if !isEditing, let onGenerate {
                settingsCard(onGenerate)
            }

            if isEditing {
                QuizEditor(questions: $questions)
            } else if questions.isEmpty {
                EmptyStateCard(systemImage: "questionmark.circle", title: "No quiz yet",
                               message: "Choose the settings above and generate a quiz from this PDF.")
            } else {
                summaryRow
                VStack(spacing: 10) {
                    ForEach(Array(questions.enumerated()), id: \.element.id) { number, question in
                        questionCard(number: number + 1, question: question)
                    }
                }
            }
        }
    }

    // MARK: - Settings

    private func settingsCard(_ onGenerate: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quiz settings")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)

            Stepper("Questions: \(questionCount)", value: $questionCount, in: 5...20)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)

            VStack(alignment: .leading, spacing: 6) {
                Text("Difficulty")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Picker("Difficulty", selection: $level) {
                    ForEach(AIService.QuizLevel.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            Button(action: onGenerate) {
                Label(questions.isEmpty ? "Generate Quiz" : "Generate New Quiz", systemImage: "sparkles")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: AppTheme.buttonHeight)
                    .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: AppTheme.buttonRadius, style: .continuous))
            }
            .buttonStyle(.plain)

            if !questions.isEmpty {
                Text("A new quiz replaces these questions. An assigned quiz only changes if it hasn't opened yet.")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .padding(14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// "10 questions · 4 options each · 8 with hints"
    private var summaryRow: some View {
        let hints = questions.filter { !($0.hint ?? "").isEmpty }.count
        return Text("\(questions.count) questions · 4 options each · \(hints) with hints")
            .font(.caption)
            .foregroundStyle(AppTheme.textSecondary)
    }

    // MARK: - Question card

    private func questionCard(number: Int, question: QuestionModel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(number). \(question.text)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(question.options.indices, id: \.self) { i in
                let isCorrect = showsAnswers && i == question.correctAnswerIndex
                HStack(spacing: 10) {
                    Text(question.letter(for: i))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(isCorrect ? Color.white : AppTheme.primary)
                        .frame(width: 24, height: 24)
                        .background(isCorrect ? AppTheme.success : AppTheme.surface.opacity(0.8), in: Circle())
                    Text(question.options[i])
                        .font(.footnote.weight(isCorrect ? .bold : .regular))
                        .foregroundStyle(AppTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if isCorrect {
                        Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(AppTheme.success)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isCorrect ? AppTheme.surface.opacity(0.85) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityLabel(isCorrect ? "\(question.letter(for: i)), \(question.options[i]), correct answer"
                                              : "\(question.letter(for: i)), \(question.options[i])")
            }

            if showsAnswers, let hint = question.hint, !hint.isEmpty {
                Label(hint, systemImage: "lightbulb")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

#Preview {
    ScrollView {
        GeneratedQuizView(
            questions: .constant([
                QuestionModel(text: "Which join returns only rows with matches in both tables?",
                              options: ["INNER JOIN", "LEFT JOIN", "FULL JOIN", "CROSS JOIN"],
                              correctAnswerIndex: 0, hint: "Think of the overlap."),
                QuestionModel(text: "Which normal form removes partial dependencies?",
                              options: ["1NF", "2NF", "3NF", "BCNF"], correctAnswerIndex: 1)
            ]),
            questionCount: .constant(10),
            level: .constant(.mixed),
            onGenerate: {})
        .padding()
    }
    .studyverseBackground()
}