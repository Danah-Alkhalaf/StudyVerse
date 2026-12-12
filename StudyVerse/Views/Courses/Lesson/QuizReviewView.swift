//
//  QuizReviewView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  "Review last attempt": the results of the student's last practice quiz
//  (score, XP, every question with their answer and the correct one),
//  without retaking it. "Try again" starts a new attempt.
//

import SwiftUI

struct QuizReviewView: View {
    @Environment(CoursesStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let lessonId: String
    @Binding var path: NavigationPath

    var body: some View {
        Group {
            if let lesson = store.lesson(id: lessonId),
               let quiz = lesson.quiz,
               let attempt = lesson.progress.lastAttempt,
               attempt.matches(quiz) {
                PracticeResultsView(
                    viewModel: PracticeQuizViewModel(reviewing: attempt, quiz: quiz, lessonTitle: lesson.title),
                    xpMessage: "+\(attempt.xpEarned) XP earned",
                    title: "Last attempt",
                    subtitle: "Taken \(attempt.finishedAt.formatted(.dateTime.day().month(.abbreviated).hour().minute()))",
                    doneTitle: "Back to quiz",
                    onRetry: retake,
                    onDone: { dismiss() })
            } else {
                VStack(spacing: 12) {
                    Spacer()
                    EmptyStateCard(systemImage: "list.bullet.clipboard", title: "Nothing to review yet",
                                   message: "Finish a practice quiz first. Your answers will be kept here.") {
                        EmptyView()
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    Spacer()
                }
            }
        }
        .studyverseBackground()
        .hidesFloatingTabBar()
    }

    /// Replaces the review with a new attempt.
    private func retake() {
        path.removeLast()
        path.append(CoursesRoute.practiceQuiz(lessonId))
    }
}
