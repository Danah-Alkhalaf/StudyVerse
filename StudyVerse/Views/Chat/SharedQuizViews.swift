//
//  SharedQuizViews.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Sharing a practice quiz in chat:
//   - QuizPickerSheet: your quizzes from Courses (+ menu → Quiz)
//   - QuizPreviewBar: the picked quiz above the message box (with ✕)
//   - SharedQuizCard: a quiz inside a message bubble
//   - SharedQuizView: taking a shared quiz, with the same screens as Courses
//

import SwiftUI

// MARK: - Picking a quiz

struct QuizPickerSheet: View {
    var onPick: (SharedQuiz) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var quizzes: [SharedQuiz] = []
    @State private var isLoading = true
    @State private var loadFailed = false

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.svSheet)
                .foregroundStyle(Color.svPurple)
                .navigationTitle("Share a Quiz")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
        }
        .tint(Color.svPurple)
        .presentationDetents([.medium, .large])
        .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            ProgressView("Loading your quizzes…")
        } else if loadFailed {
            ContentUnavailableView {
                Label("Couldn't load your quizzes", systemImage: "exclamationmark.triangle")
            } description: {
                Text("Check your connection and try again.")
            } actions: {
                Button("Try again") { Task { await load() } }
            }
        } else if quizzes.isEmpty {
            ContentUnavailableView("No quizzes yet", systemImage: "checklist",
                                   description: Text("Upload a PDF in Courses and create a quiz, then you can share it here."))
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(Array(quizzes.enumerated()), id: \.offset) { _, shared in
                        Button {
                            onPick(shared)
                            dismiss()
                        } label: {
                            row(shared)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
        }
    }

    private func row(_ shared: SharedQuiz) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checklist")
                .font(.title3)
                .frame(width: AvatarSize.medium, height: AvatarSize.medium)
                .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(shared.title)
                    .font(.svRowTitle)
                    .lineLimit(2)
                if !shared.courseName.isEmpty {
                    Text(shared.courseName)
                        .font(.svRowSubtitle)
                        .lineLimit(1)
                }
                Text(shared.detailText)
                    .font(.svMeta)
                    .foregroundStyle(Color.svSecondary)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 16))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Adds this quiz to your message")
    }

    private func load() async {
        isLoading = true
        loadFailed = false
        do {
            quizzes = try await StudyCourseService.shared.fetchQuizzes(uid: CurrentUser.id)
        } catch {
            print("❌ Couldn't load quizzes to share:", error.localizedDescription)
            loadFailed = true
        }
        isLoading = false
    }
}

// MARK: - Before sending

struct QuizPreviewBar: View {
    let shared: SharedQuiz
    var onRemove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checklist")
                .font(.title2)
                .frame(width: 48, height: 48)
                .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(shared.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(shared.detailText)
                    .font(.caption)
                    .foregroundStyle(Color.svSecondary)
            }
            Spacer(minLength: 0)
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.svSecondary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove quiz")
        }
        .foregroundStyle(Color.svPurple)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Inside a message

struct SharedQuizCard: View {
    let shared: SharedQuiz
    let isMine: Bool
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "checklist")
                        .font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(shared.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(shared.detailText)
                            .font(.caption)
                            .opacity(0.8)
                    }
                    Spacer(minLength: 0)
                }
                Text("Start Quiz")
                    .font(.svAction)
                    .foregroundStyle(isMine ? Color.svPurple : Color.white)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(isMine ? Color.white : Color.svPurple, in: Capsule())
            }
            .foregroundStyle(isMine ? Color.white : Color.svPurple)
            .padding(10)
            .frame(width: 220, alignment: .leading)
            .background((isMine ? Color.white : Color.svPurple).opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(shared.quiz.questions.isEmpty)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Practice quiz, \(shared.title), \(shared.detailText)")
        .accessibilityHint("Starts the quiz")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Taking a shared quiz

/// Same quiz and results screens as Courses. XP works the same way too, but the
/// attempt isn't saved for review, because the quiz isn't one of your lessons.
struct SharedQuizView: View {
    let shared: SharedQuiz
    let earnsXP: Bool               // tutors can try the quiz but don't earn XP

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: PracticeQuizViewModel
    @State private var xpMessage: String?

    init(shared: SharedQuiz, earnsXP: Bool) {
        self.shared = shared
        self.earnsXP = earnsXP
        _viewModel = State(initialValue: PracticeQuizViewModel(quiz: shared.quiz, lessonTitle: shared.title))
    }

    var body: some View {
        Group {
            if viewModel.isFinished {
                PracticeResultsView(viewModel: viewModel, xpMessage: xpMessage,
                                    doneTitle: "Back to chat",
                                    onRetry: restart, onDone: { dismiss() })
            } else {
                QuizPlayContent(viewModel: viewModel, onClose: { dismiss() })
                    .task(id: ObjectIdentifier(viewModel)) {
                        // The timer: one tick a second until the quiz ends.
                        while !Task.isCancelled && !viewModel.isFinished {
                            try? await Task.sleep(for: .seconds(1))
                            if !Task.isCancelled { viewModel.tick() }
                        }
                    }
            }
        }
        .studyverseBackground()
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .hidesFloatingTabBar()
        .onChange(of: viewModel.isFinished) { _, finished in
            if finished { awardXP() }
        }
    }

    private func restart() {
        xpMessage = nil
        viewModel = PracticeQuizViewModel(quiz: shared.quiz, lessonTitle: shared.title)
    }

    private func awardXP() {
        guard earnsXP else { return }
        let attempt = viewModel
        Task {
            do {
                // A retry only gives the improvement over the best attempt.
                let reward = try await QuizRewardService.shared.reward(attempt, note: "Shared quiz: \(shared.title)")
                if viewModel === attempt { xpMessage = reward.message }
            } catch {
                if viewModel === attempt { xpMessage = "Couldn't add your XP" }
            }
        }
    }
}
