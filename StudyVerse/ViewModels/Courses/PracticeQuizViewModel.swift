//
//  PracticeQuizViewModel.swift
//  StudyVerse
//
//  Owner: Malak
//
//  One attempt at a lesson's practice quiz: answers, hints, the timer for the
//  whole quiz, and the score. When the timer runs out the quiz ends and the
//  results screen opens.
//
//  XP: the reward is scaled by the score, and each hint takes
//  PracticeQuiz.hintCost (10) XP off it. It never goes below 0.
//  A retry only gives the improvement (see QuizRewardService).
//

import Foundation
import Observation

@MainActor
@Observable
final class PracticeQuizViewModel {
    let quiz: PracticeQuiz
    let lessonTitle: String

    private(set) var index = 0
    private(set) var selected: Int?
    private(set) var isChecked = false
    private(set) var answers: [Int?]            // the student's answer per question
    private(set) var hintsShown: [Int]          // hints opened per question
    var isHintPanelOpen = false
    var mascotDismissed = false                 // "I got this" for the current question
    var showsPickError = false

    private(set) var remainingSeconds: Int
    private(set) var isFinished = false
    private(set) var timedOut = false

    init(quiz: PracticeQuiz, lessonTitle: String) {
        self.quiz = quiz
        self.lessonTitle = lessonTitle
        answers = Array(repeating: nil, count: quiz.questions.count)
        hintsShown = Array(repeating: 0, count: quiz.questions.count)
        remainingSeconds = max(quiz.minutes, 1) * 60
    }

    /// Opens a saved attempt read-only, straight on the results screen.
    init(reviewing attempt: PracticeAttempt, quiz: PracticeQuiz, lessonTitle: String) {
        self.quiz = quiz
        self.lessonTitle = lessonTitle
        answers = quiz.questions.map { attempt.answers[$0.id] }
        // Only the total number of hints is kept, so it's stored on the first question.
        var hints = Array(repeating: 0, count: quiz.questions.count)
        if !hints.isEmpty { hints[0] = attempt.hintsUsed }
        hintsShown = hints
        remainingSeconds = 0
        timedOut = attempt.timedOut
        isFinished = true
    }

    /// This attempt, ready to save with the lesson's progress.
    func makeAttempt() -> PracticeAttempt {
        var picked: [String: Int] = [:]
        for (question, answer) in zip(quiz.questions, answers) {
            if let answer { picked[question.id] = answer }
        }
        return PracticeAttempt(answers: picked,
                           questionIds: quiz.questions.map(\.id),
                           correctCount: correctCount,
                           questionCount: questionCount,
                           scorePercent: scorePercent,
                           hintsUsed: hintsUsed,
                           xpEarned: xpEarned,
                           timedOut: timedOut,
                           finishedAt: .now)
    }

    // MARK: - Current question

    var question: PracticeQuestion { quiz.questions[index] }
    var questionCount: Int { quiz.questions.count }
    var isLastQuestion: Bool { index == questionCount - 1 }
    var hintsShownHere: Int { hintsShown[index] }
    var hasMoreHints: Bool { hintsShownHere < question.hints.count }

    /// Options crossed out by the hints opened so far.
    var ruledOut: Set<Int> {
        Set(question.hints.prefix(hintsShownHere).compactMap(\.rulesOutIndex))
    }

    var timerText: String {
        String(format: "%02d:%02d", remainingSeconds / 60, remainingSeconds % 60)
    }

    // MARK: - Actions

    func select(_ option: Int) {
        guard !isChecked, !ruledOut.contains(option) else { return }
        selected = option
        showsPickError = false
    }

    func check() {
        guard let selected else { showsPickError = true; return }
        answers[index] = selected
        isChecked = true
        isHintPanelOpen = false
    }

    func next() {
        guard isChecked else { return }
        if isLastQuestion {
            finish(timedOut: false)
        } else {
            index += 1
            selected = nil
            isChecked = false
            isHintPanelOpen = false
            mascotDismissed = false
            showsPickError = false
        }
    }

    func showHint() {
        guard !isChecked, hasMoreHints else { return }
        hintsShown[index] += 1
        isHintPanelOpen = true
        if let selected, ruledOut.contains(selected) { self.selected = nil }
    }

    /// Called once a second by the screen.
    func tick() {
        guard !isFinished else { return }
        remainingSeconds = max(remainingSeconds - 1, 0)
        if remainingSeconds == 0 { finish(timedOut: true) }
    }

    func finish(timedOut: Bool) {
        guard !isFinished else { return }
        self.timedOut = timedOut
        isFinished = true
    }

    // MARK: - Results

    var answeredCount: Int { answers.compactMap { $0 }.count }

    var correctCount: Int {
        zip(answers, quiz.questions).filter { $0.0 == $0.1.correctIndex }.count
    }

    var scorePercent: Int {
        guard questionCount > 0 else { return 0 }
        return Int((Double(correctCount) / Double(questionCount) * 100).rounded())
    }

    var hintsUsed: Int { hintsShown.reduce(0, +) }

    /// Time spent on this attempt, in whole minutes (at least 1).
    var studyMinutes: Int {
        let seconds = max(quiz.minutes, 1) * 60 - remainingSeconds
        return max(1, Int((Double(seconds) / 60).rounded()))
    }

    var xpEarned: Int {
        guard questionCount > 0 else { return 0 }
        let scaled = Double(quiz.xpReward) * Double(correctCount) / Double(questionCount)
        return max(0, Int(scaled.rounded()) - hintsUsed * PracticeQuiz.hintCost)
    }

    func isCorrect(_ questionIndex: Int) -> Bool {
        answers[questionIndex] == quiz.questions[questionIndex].correctIndex
    }

    func answer(at questionIndex: Int) -> Int? { answers[questionIndex] }
}
