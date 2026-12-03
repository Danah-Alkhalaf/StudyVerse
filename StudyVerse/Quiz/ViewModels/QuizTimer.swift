//
//  QuizTimer.swift
//  QuizTest
//

import Foundation
import Combine

/// Counts down the time for one question.
/// Uses the real clock (an end time), so it stays accurate even if the app goes to the background.
@MainActor
final class QuizTimer: ObservableObject {
    @Published private(set) var remaining: Int        // whole seconds left (shown as m:ss)
    @Published private(set) var progress: Double = 1  // 1 = full, 0 = empty (for the ring)
    @Published private(set) var isRunning = false
    @Published private(set) var isFinished = false

    /// Called once when the time runs out.
    var onFinish: (@MainActor () -> Void)?

    let lowTimeThreshold: Int
    private(set) var duration: Int
    private var endDate: Date?
    private var task: Task<Void, Never>?

    init(duration: Int, lowTimeThreshold: Int = 10) {
        self.duration = max(0, duration)
        self.remaining = max(0, duration)
        self.lowTimeThreshold = lowTimeThreshold
    }

    // MARK: - What the screen shows
    var isRunningLow: Bool { !isFinished && remaining <= lowTimeThreshold }

    var timeText: String {
        isFinished ? "Time's up" : String(format: "%d:%02d", remaining / 60, remaining % 60)
    }

    /// Exact time left (with fractions of a second). Used for the speed bonus.
    var secondsLeft: Double {
        guard !isFinished, let endDate else { return 0 }
        return max(0, endDate.timeIntervalSinceNow)
    }

    // MARK: - Controls
    /// Starts (or restarts) the countdown from the full time.
    func start(seconds: Int? = nil) {
        stop()
        if let seconds { duration = max(0, seconds) }
        remaining = duration
        progress = 1
        isFinished = false

        guard duration > 0 else {
            finish()
            return
        }

        endDate = Date().addingTimeInterval(TimeInterval(duration))
        isRunning = true

        task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 250_000_000) // 4 updates a second keeps the ring smooth
                guard !Task.isCancelled, let self else { return }
                self.tick()
                if self.isFinished { return }
            }
        }
    }

    /// Stops the countdown without calling onFinish.
    func stop() {
        task?.cancel()
        task = nil
        isRunning = false
    }

    // MARK: - Private
    private func tick() {
        guard let endDate else { return }
        let secondsLeft = max(0, endDate.timeIntervalSinceNow)

        progress = duration > 0 ? secondsLeft / Double(duration) : 0

        let wholeSeconds = Int(secondsLeft.rounded(.up))
        if wholeSeconds != remaining { remaining = wholeSeconds }

        if secondsLeft <= 0 { finish() }
    }

    private func finish() {
        stop()
        endDate = nil
        remaining = 0
        progress = 0
        isFinished = true
        onFinish?()
    }
}
