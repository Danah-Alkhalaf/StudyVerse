//
//  LiveQuizViewModel.swift
//  StudyVerse
//
//  Created by Noori on 25/12/2026.
//
//  Live mode: everyone in the group answers the same question at the same time.
//  The host's phone moves the game along (question → reveal → next question),
//  and every phone follows the group document in Firestore.
//
//  This view model keeps this player's answers and points, and builds the final
//  result with the same scoring rules as own-pace quizzes (QuizScoring).
//

import Foundation
import Combine

@MainActor
final class LiveQuizViewModel: ObservableObject {
    let quiz: QuizModel
    let timer: QuizTimer

    /// Set by the screen: work out daily/streak bonuses from the student's history.
    var bonusXP: (@MainActor () -> [XPItem])?
    var bonusCoins: (@MainActor () -> [CoinItem])?
    /// Called when this player locks an answer (to send their progress to the group).
    var onAnswer: (@MainActor (_ questionIndex: Int, _ points: Int, _ isCorrect: Bool) -> Void)?
    /// Called on the host's phone when the time runs out.
    var onTimeUp: (@MainActor () -> Void)?

    /// The question everyone is on.
    @Published private(set) var index = 0
    @Published private(set) var phase: GroupModel.LivePhase = .answering
    @Published private(set) var selectedIndex: Int?
    /// true once this player locked their answer for the current question.
    @Published private(set) var isLocked = false
    /// Points so far.
    @Published private(set) var points = 0
    /// Points from the last revealed question (for "+134").
    @Published private(set) var lastPoints = 0
    @Published var result: QuizResultModel?

    /// Answers by question index.
    private var records: [Int: QuestionResult] = [:]
    private var hasSynced = false

    init(quiz: QuizModel) {
        self.quiz = quiz
        self.timer = QuizTimer(duration: quiz.secondsPerQuestion)
        timer.onFinish = { [weak self] in
            self?.onTimeUp?()
        }
    }

    // MARK: - What the screen shows
    var question: QuestionModel? {
        quiz.questions.indices.contains(index) ? quiz.questions[index] : nil
    }

    var questionNumber: Int { index + 1 }
    var totalQuestions: Int { quiz.questionCount }
    var isLastQuestion: Bool { index >= totalQuestions - 1 }

    /// This player's answer to the current question, once it's recorded.
    var currentRecord: QuestionResult? { records[index] }

    var canAnswer: Bool { phase == .answering && !isLocked && !timer.isFinished && result == nil }

    // MARK: - Following the host

    /// Call whenever the group changes. Moves this phone to the group's question and phase.
    func sync(with group: GroupModel) {
        guard result == nil, group.liveMode, group.hasStarted else { return }
        let groupIndex = min(group.liveQuestion ?? 0, max(0, totalQuestions - 1))
        let groupPhase = group.livePhase ?? .answering

        // A new question started (or we just opened the game).
        if !hasSynced || groupIndex != index {
            // Anything we didn't answer before this question counts as skipped.
            for skipped in 0..<groupIndex where records[skipped] == nil {
                recordCurrent(at: skipped, selected: skipped == index ? selectedIndex : nil, secondsLeft: 0)
            }
            index = groupIndex
            selectedIndex = nil
            isLocked = false
            hasSynced = true
            phase = .answering
            if groupPhase == .answering, let end = group.liveQuestionEndsAt {
                timer.start(until: end, total: quiz.secondsPerQuestion)
            }
        }

        guard groupPhase != phase else { return }
        phase = groupPhase

        switch groupPhase {
        case .answering:
            if let end = group.liveQuestionEndsAt {
                timer.start(until: end, total: quiz.secondsPerQuestion)
            }
        case .reveal:
            timer.stop()
            // Time's up without locking: the picked answer still counts (no speed bonus).
            if records[index] == nil {
                recordCurrent(at: index, selected: selectedIndex, secondsLeft: 0)
                isLocked = true
            }
            lastPoints = records[index]?.points ?? 0
        case .finished:
            timer.stop()
            finish()
        }
    }

    // MARK: - Answering

    func select(_ option: Int) {
        guard canAnswer else { return }
        selectedIndex = option
    }

    /// Locks the picked answer. Faster = more points, like own-pace quizzes.
    func lockAnswer() {
        guard canAnswer, selectedIndex != nil else { return }
        recordCurrent(at: index, selected: selectedIndex, secondsLeft: timer.secondsLeft)
        isLocked = true
    }

    func stop() {
        timer.stop()
    }

    // MARK: - Private

    private func recordCurrent(at questionIndex: Int, selected: Int?, secondsLeft: Double) {
        guard quiz.questions.indices.contains(questionIndex), records[questionIndex] == nil else { return }
        let question = quiz.questions[questionIndex]
        let isCorrect = selected == question.correctAnswerIndex
        let earned = QuizScoring.points(
            isCorrect: isCorrect,
            secondsLeft: secondsLeft,
            secondsAllowed: quiz.secondsPerQuestion,
            usedHint: false
        )
        records[questionIndex] = QuestionResult(
            questionID: question.id,
            selectedIndex: selected,
            isCorrect: isCorrect,
            secondsTaken: max(0, Double(quiz.secondsPerQuestion) - secondsLeft),
            usedHint: false,
            points: earned
        )
        points += earned
        onAnswer?(questionIndex, points, isCorrect)
    }

    /// The game ended: anything not answered counts as skipped, then build the result.
    private func finish() {
        for questionIndex in quiz.questions.indices where records[questionIndex] == nil {
            recordCurrent(at: questionIndex, selected: questionIndex == index ? selectedIndex : nil, secondsLeft: 0)
        }
        let ordered = quiz.questions.indices.compactMap { records[$0] }
        result = QuizScoring.makeResult(
            for: quiz,
            records: ordered,
            bonusXP: bonusXP?() ?? [],
            bonusCoins: bonusCoins?() ?? []
        )
    }
}
