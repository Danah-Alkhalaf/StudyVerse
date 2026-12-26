//
//  StudySessionViews.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Study sessions in group chats (model: StudySession.swift):
//   - StudySessionBar: the live bar at the top of the conversation
//   - ChatEventRow: the "session started" line and the end-of-session summary
//   - SessionQuestionsSheet: every question in the live session
//   - StartSessionSheet: the topic, asked when a session is started
//

import SwiftUI

// MARK: - Live bar

struct StudySessionBar: View {
    let session: StudySession
    let questionCount: Int
    let openQuestionCount: Int
    let canEnd: Bool
    var onShowQuestions: () -> Void
    var onEnd: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(AppTheme.success)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.topic.isEmpty ? "Study session" : "Study session · \(session.topic)")
                    .font(.svRowTitle)
                    .lineLimit(1)
                Button(action: onShowQuestions) {
                    Text(details)
                        .font(.svMeta)
                        .foregroundStyle(Color.svSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows the questions in this session")
            }
            Spacer(minLength: 0)
            if canEnd {
                Button("End", action: onEnd)
                    .font(.svAction)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 32)
                    .background(Color.svPurple, in: Capsule())
                    .accessibilityLabel("End study session")
            }
        }
        .foregroundStyle(Color.svPurple)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
        .padding(.top, 6)
        .accessibilityElement(children: .contain)
    }

    /// "Started 7:30 PM · 3 questions, 1 open"
    private var details: String {
        var text = "Started \(session.startedAt.formatted(date: .omitted, time: .shortened))"
        if questionCount > 0 {
            text += " · \(questionCount) question\(questionCount == 1 ? "" : "s")"
            if openQuestionCount > 0 { text += ", \(openQuestionCount) open" }
        } else {
            text += " · Ask a question with ❓"
        }
        return text
    }
}

// MARK: - Started / ended lines

struct ChatEventRow: View {
    let message: MessageModel
    var onCreateAISummary: () async -> String?      // returns an error message, or nil

    var body: some View {
        if message.kind == .sessionEnded, let summary = message.summary {
            SessionSummaryCard(summary: summary, onCreateAISummary: onCreateAISummary)
        } else {
            Label(message.text, systemImage: "book.circle.fill")
                .font(.svMetaBold)
                .foregroundStyle(Color.svPurple)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.svTealLight, in: Capsule())
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
        }
    }
}

struct SessionSummaryCard: View {
    let summary: SessionSummary
    var onCreateAISummary: () async -> String?

    @State private var isGenerating = false
    @State private var aiError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Study session ended", systemImage: "checkmark.seal.fill")
                .font(.svRowTitle)
            if !summary.topic.isEmpty {
                Text(summary.topic)
                    .font(.svRowSubtitle)
            }

            HStack(spacing: 8) {
                chip("\(summary.minutes) min")
                chip("\(summary.messageCount) message\(summary.messageCount == 1 ? "" : "s")")
                chip("\(summary.questionCount) question\(summary.questionCount == 1 ? "" : "s")")
            }

            if !summary.unansweredQuestions.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Still unanswered")
                        .font(.svMetaBold)
                    ForEach(Array(summary.unansweredQuestions.enumerated()), id: \.offset) { _, question in
                        Label(question, systemImage: "questionmark.circle")
                            .font(.svRowSubtitle)
                            .lineLimit(2)
                    }
                }
            }

            Divider()
            aiSection
        }
        .foregroundStyle(Color.svPurple)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 16))
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var aiSection: some View {
        if let sections = summary.aiSummary, !sections.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("AI summary", systemImage: "sparkles")
                    .font(.svMetaBold)
                ForEach(sections) { section in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(section.label.capitalized)
                            .font(.svMetaBold)
                        Text(section.text)
                            .font(.svRowSubtitle)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    Task {
                        isGenerating = true
                        aiError = await onCreateAISummary()
                        isGenerating = false
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isGenerating { ProgressView().tint(Color.svPurple) } else { Image(systemName: "sparkles") }
                        Text(isGenerating ? "Creating summary…" : "Create AI summary")
                    }
                    .font(.svAction)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(AppTheme.surface, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isGenerating)
                if let aiError {
                    Text(aiError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.svBadge)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(AppTheme.surface, in: Capsule())
    }
}

// MARK: - Questions in the live session

struct SessionQuestionsSheet: View {
    let viewModel: ChatViewModel
    var onSelect: (String) -> Void          // message id: scroll the chat to it

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.sessionQuestions.isEmpty {
                    ContentUnavailableView("No questions yet", systemImage: "questionmark.bubble",
                                           description: Text("Tap ❓ next to the message box to send a message as a question."))
                } else {
                    List(viewModel.sessionQuestions) { question in
                        Button {
                            if let id = question.id { onSelect(id) }
                        } label: {
                            row(question)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.svSheet)
                    }
                    .listStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.svSheet)
            .foregroundStyle(Color.svPurple)
            .navigationTitle("Questions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
        .tint(Color.svPurple)
        .presentationDetents([.medium, .large])
    }

    private func row(_ question: MessageModel) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: question.isOpenQuestion ? "questionmark.circle" : "checkmark.circle.fill")
                .foregroundStyle(question.isOpenQuestion ? Color.svPurple : AppTheme.success)
            VStack(alignment: .leading, spacing: 2) {
                Text(question.text)
                    .font(.svRowSubtitle)
                    .lineLimit(3)
                Text("\(viewModel.isMine(question) ? "You" : viewModel.handle(for: question.senderId)) · \(question.isOpenQuestion ? "Open" : "Answered")")
                    .font(.svMeta)
                    .foregroundStyle(Color.svSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows this question in the chat")
    }
}

// MARK: - Starting a session

struct StartSessionSheet: View {
    var onStart: (String) async -> Bool         // topic → true if started

    @Environment(\.dismiss) private var dismiss
    @State private var topic = ""
    @State private var isStarting = false
    @State private var failed = false
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("Everyone in the group gets a notification, and the chat shows the session until you end it. Members can send messages as ❓ questions.")
                    .font(.svRowSubtitle)
                    .foregroundStyle(Color.svSecondary)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Topic (optional)")
                        .font(.svMetaBold)
                    TextField("e.g. Chapter 3 – Normalisation", text: $topic)
                        .focused($isFocused)
                        .submitLabel(.go)
                        .onSubmit(start)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 12))
                }

                if failed {
                    Text("Couldn't start the session. Check your connection and try again.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Button(action: start) {
                    Group {
                        if isStarting { ProgressView().tint(.white) } else { Text("Start Session") }
                    }
                    .font(.svButton)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Color.svPurple, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isStarting)
                Spacer(minLength: 0)
            }
            .padding()
            .foregroundStyle(Color.svPurple)
            .background(Color.svSheet)
            .navigationTitle("Start Study Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .tint(Color.svPurple)
        .presentationDetents([.medium])
        .onAppear { isFocused = true }
    }

    private func start() {
        guard !isStarting else { return }
        if topic.count > 60 { topic = String(topic.prefix(60)) }
        Task {
            isStarting = true
            failed = false
            if await onStart(topic) { dismiss() } else { failed = true }
            isStarting = false
        }
    }
}
