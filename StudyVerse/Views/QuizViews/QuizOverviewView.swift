//
//  QuizOverviewView.swift
//  StudyVerse
//
//  Branch: feature/notifications
//  Owner: Fatima Hajeeh
//
//  "Quiz" screen: due date, questions, time limit, attempts, tips, Start Quiz.
//  `onStart` is where Noor's quiz question screen plugs in.
//

import SwiftUI
import Combine

/// Icon + title on the left, value on the right (used on two screens).
struct InfoRow: View {
    let systemImage: String
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(systemImage: systemImage)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
            Spacer()
            Text(value).font(.subheadline).foregroundStyle(AppTheme.textSecondary).multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

struct QuizOverviewView: View {
    let quiz: QuizReminder
    var onStart: ((QuizReminder) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var feedback: FeedbackMessage?

    private var dueText: String {
        "\(quiz.dueDate.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))) · "
        + quiz.dueDate.formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Quiz", showsBack: true, onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("FROM \(quiz.tutorName.uppercased())")
                            .font(.caption.weight(.semibold)).foregroundStyle(AppTheme.textSecondary)
                        Text(quiz.title).font(.title.bold()).foregroundStyle(AppTheme.textPrimary)
                        Divider().overlay(AppTheme.surface.opacity(0.7))
                        InfoRow(systemImage: "clock", title: "Due", value: dueText)
                        InfoRow(systemImage: "doc.text", title: "Questions", value: "\(quiz.questionCount)")
                        InfoRow(systemImage: "timer", title: "Time limit", value: "\(quiz.minutes) min")
                        InfoRow(systemImage: "checkmark.circle", title: "Attempts", value: "\(quiz.attempts)")
                    }
                    .cardStyle()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Before you start").font(.title3.bold()).foregroundStyle(AppTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        ForEach([
                            "Find a quiet place and make sure your connection is stable.",
                            "The timer starts when you tap Start Quiz and cannot be paused.",
                            "You earn XP and coins for every correct answer."
                        ], id: \.self) { tip in
                            HStack(alignment: .top, spacing: 8) {
                                Text("•").font(.body.bold())
                                Text(tip).font(.subheadline)
                            }
                            .foregroundStyle(AppTheme.textPrimary)
                            .accessibilityElement(children: .combine)
                        }
                    }

                    VStack(spacing: 8) {
                        Button("Start Quiz") { start() }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(quiz.isPastDue)
                        if quiz.isPastDue {
                            Label("This quiz is past its deadline.", systemImage: "exclamationmark.circle")
                                .font(.footnote).foregroundStyle(AppTheme.error)
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .studyverseBackground()
        .toolbar(.hidden, for: .navigationBar)
        .feedbackBanner($feedback)
    }

    private func start() {
        if let onStart {
            onStart(quiz)
        } else {
            feedback = FeedbackMessage(kind: .info, title: "Quiz isn't connected yet",
                                       subtitle: "The quiz questions will open here once that screen is added.")
        }
    }
}

#Preview {
    NavigationStack { QuizOverviewView(quiz: .sample) }
}
