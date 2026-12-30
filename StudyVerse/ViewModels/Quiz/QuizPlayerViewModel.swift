import Foundation
import Combine

/// Runs a quiz: questions, chosen answers, hints, the deadline and the final result.
/// The countdown lives in QuizTimer, the rules in QuizScoring/XPSystem/CoinSystem, and the wallet in PlayerStore.
@MainActor
final class QuizPlayerViewModel: ObservableObject {
    let quiz: QuizModel
    let timer: QuizTimer
    /// When an assigned quiz closes. nil = no deadline (group quizzes).
    let deadline: Date?

    /// Set by the screen: work out daily/streak bonuses from the student's history.
    var bonusXP: (@MainActor () -> [XPItem])?
    var bonusCoins: (@MainActor () -> [CoinItem])?

    @Published private(set) var index = 0
    @Published private(set) var selectedIndex: Int?
    @Published private(set) var isTimeUp = false
    @Published private(set) var hintShown = false
    @Published private(set) var points = 0          // running total so far
    @Published var result: QuizResultModel?
    /// Shows the "This quiz has closed" alert.
    @Published var quizClosed = false

    /// How long "Time's up" stays on screen before moving on.
    static let timeUpPause: UInt64 = 1_500_000_000

    private var records: [QuestionResult] = []
    private var hasStarted = false
    private var advanceTask: Task<Void, Never>?
    private var deadlineTask: Task<Void, Never>?
    private var pendingResult: QuizResultModel?

    init(quiz: QuizModel, deadline: Date? = nil) {
        self.quiz = quiz
        self.deadline = deadline
        self.timer = QuizTimer(duration: quiz.secondsPerQuestion)
        timer.onFinish = { [weak self] in
            self?.handleTimeUp()
        }
    }

    // MARK: - What the screen shows
    var question: QuestionModel? {
        quiz.questions.indices.contains(index) ? quiz.questions[index] : nil
    }

    var questionNumber: Int { index + 1 }
    var totalQuestions: Int { quiz.questionCount }
    var isLastQuestion: Bool { index >= totalQuestions - 1 }
    var hintsUsed: Int { records.filter(\.usedHint).count + (hintShown ? 1 : 0) }

    private var isFinished: Bool { result != nil || pendingResult != nil }

    func canUseHint(coins: Int) -> Bool {
        !hintShown && !isTimeUp && !isFinished && (question?.hasHint ?? false) && coins >= quiz.hintCost
    }

    func hintButtonTitle(coins: Int) -> String {
        if hintShown { return "\(coins) coins left" }
        if !(question?.hasHint ?? false) { return "No hint" }
        if coins < quiz.hintCost { return "Not enough coins" }
        return "Hint · \(quiz.hintCost) coins"
    }

    var bubbleText: String {
        if pendingResult != nil { return "This quiz has closed. Your answers were submitted." }
        if isTimeUp { return "Time's up! Moving to the next question…" }
        return hintShown ? "Hint: \(question?.hint ?? "")" : "Stuck? I can give you a hint!"
    }

    // MARK: - Actions
    /// Starts the first question's timer and watches the deadline (only once).
    func start() {
        guard !hasStarted, !isFinished else { return }
        hasStarted = true
        startQuestion()
        watchDeadline()
    }

    /// Stops everything (e.g. when leaving the screen).
    func stop() {
        timer.stop()
        advanceTask?.cancel()
        advanceTask = nil
        deadlineTask?.cancel()
        deadlineTask = nil
    }

    func select(_ option: Int) {
        guard !isTimeUp, !isFinished else { return }
        selectedIndex = option
    }

    /// Call after the coins were successfully spent.
    func showHint() {
        hintShown = true
    }

    /// Scores the current question and moves on (or finishes on the last question).
    func next() {
        guard !isFinished else { return }

        // Backup check in case the deadline passed while the app was in the background.
        if let deadline, Date() >= deadline {
            handleDeadline()
            return
        }

        let secondsLeft = isTimeUp ? 0 : timer.secondsLeft   // read before stopping the timer

        advanceTask?.cancel()
        advanceTask = nil
        timer.stop()

        if let question {
            record(question, secondsLeft: secondsLeft)
        }

        if isLastQuestion {
            finish()
        } else {
            index += 1
            selectedIndex = nil
            hintShown = false
            startQuestion()
        }
    }

    /// The student leaves a channel quiz with ✕: their answers so far are submitted
    /// (questions left count as skipped), so the attempt is saved and the tutor sees it.
    func submitEarly() {
        guard !isFinished else { return }
        wrapUpEarly()
        isTimeUp = false
        result = makeResult()
    }

    /// Called from the "This quiz has closed" alert.
    func showResults() {
        guard let pendingResult else { return }
        result = pendingResult
        self.pendingResult = nil
    }

    // MARK: - Private
    private func record(_ question: QuestionModel, secondsLeft: Double) {
        let isCorrect = selectedIndex == question.correctAnswerIndex
        let earned = QuizScoring.points(
            isCorrect: isCorrect,
            secondsLeft: secondsLeft,
            secondsAllowed: quiz.secondsPerQuestion,
            usedHint: hintShown
        )

        records.append(QuestionResult(
            questionID: question.id,
            selectedIndex: selectedIndex,
            isCorrect: isCorrect,
            secondsTaken: max(0, Double(quiz.secondsPerQuestion) - secondsLeft),
            usedHint: hintShown,
            points: earned
        ))
        points += earned
    }

    private func startQuestion() {
        isTimeUp = false
        timer.start(seconds: quiz.secondsPerQuestion)
    }

    /// Shows "Time's up" for a moment, then moves on.
    /// If an answer was picked, it still counts (with no speed bonus).
    private func handleTimeUp() {
        isTimeUp = true
        advanceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: QuizPlayerViewModel.timeUpPause)
            guard !Task.isCancelled, let self, self.isTimeUp else { return }
            self.next()
        }
    }

    /// Waits until the quiz closes, then submits automatically.
    private func watchDeadline() {
        guard let deadline else { return }
        let wait = deadline.timeIntervalSinceNow

        guard wait > 0 else {
            handleDeadline()
            return
        }

        deadlineTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.handleDeadline()
        }
    }

    /// The quiz closed mid-way: save the current answer, mark the rest as skipped, and submit.
    private func handleDeadline() {
        guard !isFinished else { return }
        wrapUpEarly()
        isTimeUp = true
        pendingResult = makeResult()
        quizClosed = true
    }

    /// Stops the timers, saves the current answer and marks the questions left as skipped.
    /// Used when the quiz closes mid-way and when the student leaves a channel quiz early.
    private func wrapUpEarly() {
        let secondsLeft = isTimeUp ? 0 : timer.secondsLeft
        timer.stop()
        advanceTask?.cancel()
        advanceTask = nil
        deadlineTask?.cancel()
        deadlineTask = nil

        if let question {
            record(question, secondsLeft: secondsLeft)
        }

        for skipped in quiz.questions.dropFirst(index + 1) {
            records.append(QuestionResult(
                questionID: skipped.id,
                selectedIndex: nil,
                isCorrect: false,
                secondsTaken: 0,
                usedHint: false,
                points: 0
            ))
        }
    }

    private func finish() {
        isTimeUp = false
        deadlineTask?.cancel()
        deadlineTask = nil
        result = makeResult()
    }

    private func makeResult() -> QuizResultModel {
        QuizScoring.makeResult(
            for: quiz,
            records: records,
            bonusXP: bonusXP?() ?? [],
            bonusCoins: bonusCoins?() ?? []
        )
    }
}
