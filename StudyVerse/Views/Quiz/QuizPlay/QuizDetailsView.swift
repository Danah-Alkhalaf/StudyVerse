//
//  QuizDetailsView.swift
//  StudyVerse
//

import SwiftUI

/// Screen 11: details of a quiz a tutor assigned in a channel.
/// Updates every second, so it opens and closes on its own.
/// Students get one attempt. After that, the button shows their results.
struct QuizDetailsView: View {
    let quiz: QuizModel
    /// Passed in by the channel screen (your teammate's part).
    let channelName: String
    let tutorName: String
    /// false for tutors: they see what students see, but can't take it.
    var canStart = true
    /// The attempt saved online (ChannelQuizFlow passes it). nil = not taken yet.
    var submittedResult: QuizResultModel? = nil
    /// true while ChannelQuizFlow is still checking for a saved attempt.
    var isCheckingAttempt = false
    /// The student already saw these details on the material's Quiz tab and tapped Start:
    /// go straight to the first question (once we know they haven't taken it yet).
    var startsImmediately = false

    @Environment(\.quizHistory) private var history
    @State private var startQuiz = false
    @State private var showResults = false
    @State private var now = Date()
    @State private var didAutoStart = false

    /// Still deciding whether to skip this page (no flash of the details screen).
    private var isOpeningQuiz: Bool {
        startsImmediately && !didAutoStart && isCheckingAttempt
    }

    private var status: QuizModel.Status { quiz.status(at: now) }

    /// This student's result, if they already took it: the one saved online first,
    /// then the one saved on this phone.
    private var myResult: QuizResultModel? {
        submittedResult ?? history?.attempts.first { $0.quiz.id == quiz.id }?.result
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                QuizScreenHeader(title: "Quiz")
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        titleBlock
                        if canStart, let myResult {
                            yourResultCard(myResult)
                        } else {
                            countdownBanner
                        }
                        datesRow
                        factsRow
                        if !quiz.instructions.isEmpty {
                            instructionsCard
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 24)
                }

                startButton
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
        .task {
            // Tick every second so the countdown and the button stay up to date.
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                now = Date()
            }
        }
        .sensoryFeedback(.success, trigger: status) { old, new in
            old == .scheduled && new == .open
        }
        .animation(.easeOut(duration: 0.25), value: status)
        .overlay {
            if isOpeningQuiz {
                ZStack {
                    AppBackground()
                    VStack(spacing: 12) {
                        ProgressView().tint(Theme.indigo)
                        Text("Opening the quiz…")
                            .scaledFont(size: 15, weight: .semibold)
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
        }
        .onChange(of: isCheckingAttempt, initial: true) { _, _ in autoStartIfNeeded() }
        .navigationDestination(isPresented: $startQuiz) {
            QuizQuestionView(
                quiz: quiz,
                assignment: QuizAssignmentInfo(
                    tutorName: tutorName,
                    channelName: channelName,
                    dueDate: quiz.endDate
                )
            )
        }
        .navigationDestination(isPresented: $showResults) {
            if let myResult {
                QuizResultsView(
                    quiz: quiz,
                    result: myResult,
                    kind: .channel,
                    isReview: true
                )
            }
        }
    }

    /// Skips this page when the student came from the Quiz tab's Start: only if the
    /// quiz is open and they haven't taken it (otherwise this page explains why).
    private func autoStartIfNeeded() {
        guard startsImmediately, !didAutoStart, canStart, !isCheckingAttempt else { return }
        didAutoStart = true
        guard myResult == nil, quiz.status() == .open, quiz.questionCount > 0 else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true      // open the question without sliding past this page
        withTransaction(transaction) { startQuiz = true }
    }

    // MARK: - Title, channel, status
    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                Text(quiz.title)
                    .scaledFont(size: 24, weight: .bold)
                Spacer(minLength: 8)
                StatusPill(status: status)
            }
            Text("\(channelName) · \(tutorName)")
                .scaledFont(size: 14)
                .foregroundStyle(Theme.muted)
        }
    }

    // MARK: - Already submitted
    private func yourResultCard(_ result: QuizResultModel) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark.seal.fill")
                .scaledFont(size: 20, weight: .semibold)
                .frame(width: 46, height: 46)
                .background(Theme.sky, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text("You've submitted this quiz")
                    .scaledFont(size: 15, weight: .bold)
                Text("\(result.percentage)% · \(result.correctCount)/\(result.totalQuestions) correct · \(result.points) pts")
                    .scaledFont(size: 13)
                    .foregroundStyle(Theme.muted)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .card(padding: 14)
        .accessibilityElement(children: .combine)
    }

    // MARK: - "Opens in…" / "Closes in…"
    @ViewBuilder
    private var countdownBanner: some View {
        if status != .draft {
            let closingSoon = quiz.isClosingSoon(at: now)

            HStack(spacing: 10) {
                Image(systemName: status == .closed ? "lock.fill" : "clock.fill")
                    .scaledFont(size: 16, weight: .semibold)
                Text(quiz.scheduleText(at: now))
                    .scaledFont(size: 15, weight: .semibold)
                    .monospacedDigit()
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(
                closingSoon ? Theme.yellow : (status == .closed ? Theme.disabled : AppTheme.surface),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(closingSoon ? Color.clear : Theme.cardBorder, lineWidth: 1)
            )
            .foregroundStyle(status == .closed ? Theme.disabledText : Theme.indigo)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Starts / Ends
    private var datesRow: some View {
        HStack(spacing: 12) {
            DateCard(label: "Starts", date: quiz.startDate)
            DateCard(label: "Ends", date: quiz.endDate)
        }
    }

    // MARK: - Questions / time / hint cost
    private var factsRow: some View {
        HStack(spacing: 10) {
            FactTile(value: "\(quiz.questionCount)", label: "Questions")
            FactTile(value: "\(quiz.secondsPerQuestion) sec", label: "Each")
            FactTile(value: "\(quiz.hintCost)", label: "Coins / hint")
        }
    }

    // MARK: - Instructions (only if the tutor wrote some)
    private var instructionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("INSTRUCTIONS", systemImage: "list.bullet.rectangle")
                .scaledFont(size: 13, weight: .bold)
                .tracking(0.6)

            Text(quiz.instructions)
                .scaledFont(size: 16, design: .serif)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 18)
    }

    // MARK: - Start / See results / why you can't yet
    @ViewBuilder
    private var startButton: some View {
        if !canStart {
            Button("Students start the quiz here") {}
                .buttonStyle(.primaryAction)
                .disabled(true)
        } else if isCheckingAttempt {
            Button("Checking…") {}
                .buttonStyle(.primaryAction)
                .disabled(true)
        } else if myResult != nil {
            Button("See your results") { showResults = true }
                .buttonStyle(.primaryAction)
        } else {
            switch status {
            case .open, .draft:
                Button("Start") { startQuiz = true }
                    .buttonStyle(.primaryAction)
                    .disabled(quiz.questionCount == 0)
            case .scheduled:
                Button(quiz.scheduleText(at: now)) {}
                    .buttonStyle(.primaryAction)
                    .disabled(true)
            case .closed:
                Button("This quiz has closed") {}
                    .buttonStyle(.primaryAction)
                    .disabled(true)
            }
        }
    }
}

// MARK: - "Open now" / "Opens soon" / "Closed"
struct StatusPill: View {
    let status: QuizModel.Status

    var body: some View {
        Text(title)
            .scaledFont(size: 12, weight: .bold)
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(background, in: Capsule())
    }

    private var title: String {
        switch status {
        case .open: return "Open now"
        case .scheduled: return "Opens soon"
        case .closed: return "Closed"
        case .draft: return "Practice"
        }
    }

    private var background: Color {
        switch status {
        case .open: return Theme.indigo
        case .scheduled: return Theme.yellow
        case .closed: return Theme.disabled
        case .draft: return Theme.mint
        }
    }

    private var foreground: Color {
        switch status {
        case .open: return .white
        case .closed: return Theme.disabledText
        default: return Theme.indigo
        }
    }
}

// MARK: - Date card (Starts / Ends)
struct DateCard: View {
    let label: String
    let date: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .scaledFont(size: 13)
                .foregroundStyle(Theme.muted)
            Text(DateCard.dayText(date))
                .scaledFont(size: 18, weight: .bold)
            Text(DateCard.timeText(date))
                .scaledFont(size: 14)
                .foregroundStyle(Theme.muted)
        }
        .card(padding: 14)
        .accessibilityElement(children: .combine)
    }

    /// e.g. "Oct 21"
    static func dayText(_ date: Date?) -> String {
        date?.formatted(.dateTime.month(.abbreviated).day()) ?? "Not set"
    }

    /// e.g. "6:00 PM"
    static func timeText(_ date: Date?) -> String {
        date?.formatted(date: .omitted, time: .shortened) ?? " "
    }
}

// MARK: - Small fact tile
struct FactTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .scaledFont(size: 20, weight: .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label)
                .scaledFont(size: 12)
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Theme.mint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.cardBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Previews (sample data only shows here, never in the app)
#Preview("Open") {
    NavigationStack {
        QuizDetailsView(quiz: QuizModel.sample, channelName: "Biology channel", tutorName: "Ms. Layla")
    }
    .environmentObject(PlayerStore())
}

#Preview("Already submitted") {
    let quiz = QuizModel.sample
    let history = QuizHistoryStore(previewAttempts: [
        QuizAttempt(quiz: quiz, result: QuizResultModel.sample(for: quiz), mode: .channel, channelName: "Biology channel")
    ])
    return NavigationStack {
        QuizDetailsView(quiz: quiz, channelName: "Biology channel", tutorName: "Ms. Layla")
    }
    .environment(\.quizHistory, history)
    .environmentObject(PlayerStore())
}

#Preview("Tutor view") {
    NavigationStack {
        QuizDetailsView(quiz: QuizModel.sample, channelName: "Biology channel", tutorName: "Ms. Layla", canStart: false)
    }
    .environmentObject(PlayerStore())
}

#Preview("Opens in 15 seconds") {
    let quiz = QuizModel(
        title: "Chapter 4 Quiz",
        instructions: "Answer each question before the timer runs out. Hints cost coins.",
        materialName: "Chapter 4.pdf",
        questions: QuestionModel.samples,
        createdBy: "tutor-layla",
        channelID: "biology-channel",
        startDate: Date().addingTimeInterval(15),
        endDate: Date().addingTimeInterval(2 * 60 * 60)
    )
    return NavigationStack {
        QuizDetailsView(quiz: quiz, channelName: "Biology channel", tutorName: "Ms. Layla")
    }
    .environmentObject(PlayerStore())
}

#Preview("Closing soon") {
    let quiz = QuizModel(
        title: "Chapter 3 Quiz",
        materialName: "Chapter 3.pdf",
        questions: QuestionModel.samples,
        createdBy: "tutor-layla",
        channelID: "biology-channel",
        startDate: Date().addingTimeInterval(-60 * 60),
        endDate: Date().addingTimeInterval(40 * 60)
    )
    return NavigationStack {
        QuizDetailsView(quiz: quiz, channelName: "Biology channel", tutorName: "Ms. Layla")
    }
    .environmentObject(PlayerStore())
}

#Preview("Closed, no instructions") {
    let quiz = QuizModel(
        title: "Chapter 2 Quiz",
        materialName: "Chapter 2.pdf",
        questions: QuestionModel.samples,
        createdBy: "tutor-layla",
        channelID: "biology-channel",
        startDate: Date().addingTimeInterval(-5 * 24 * 60 * 60),
        endDate: Date().addingTimeInterval(-1 * 24 * 60 * 60)
    )
    return NavigationStack {
        QuizDetailsView(quiz: quiz, channelName: "Biology channel", tutorName: "Ms. Layla")
    }
    .environmentObject(PlayerStore())
}
