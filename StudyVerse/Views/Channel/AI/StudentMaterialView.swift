//
//  StudentMaterialView.swift
//  StudyVerse
//
//  Student: one material the tutor assigned, with a tab for each part the
//  tutor shared (Notes | Summary | Cards | Quiz). The Quiz tab shows the
//  schedule and opens the quiz screens (QuizDetailsView).
//

import SwiftUI

struct StudentMaterialView: View {
    let viewModel: ChannelDetailViewModel
    let materialId: String

    @State private var tab: ContentKind = .notes
    @State private var showsText = false
    @State private var showsQuiz = false

    init(viewModel: ChannelDetailViewModel, materialId: String) {
        self.viewModel = viewModel
        self.materialId = materialId
    }

    private var material: MaterialModel? { viewModel.material(id: materialId) }
    private var quiz: QuizModel? {
        guard let quiz = viewModel.quiz(for: material), quiz.status() != .draft else { return nil }
        return quiz
    }

    /// Only what the tutor shared, in tab order.
    private var tabs: [ContentKind] {
        guard let material else { return [] }
        return ContentKind.allCases.filter { kind in
            kind == .quiz ? quiz != nil : material.isShared(kind)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: material?.title ?? "Material") {
                if material?.isTextShared == true {
                    HeaderCircleButton(systemImage: "doc.text", label: "Read the PDF text") { showsText = true }
                }
            }

            if let material, material.isVisibleToStudents() {
                if tabs.count > 1 {
                    PillSwitch(options: tabs, selection: $tab) { $0.tabTitle }
                        .padding(.horizontal, AppTheme.screenPadding)
                        .padding(.bottom, 8)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if tabs.isEmpty {
                            textOnly(material)
                        } else {
                            content(material)
                        }
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.vertical, 8)
                    .padding(.bottom, 90)
                }
            } else {
                Spacer()
                EmptyStateCard(systemImage: "lock", title: "Not available",
                               message: "Your tutor hasn't shared this material yet.")
                    .padding(.horizontal, AppTheme.screenPadding)
                Spacer()
            }
        }
        .studyverseBackground()
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if let first = tabs.first, !tabs.contains(tab) { tab = first } }
        .onChange(of: tabs) { _, newTabs in
            if !newTabs.contains(tab), let first = newTabs.first { tab = first }
        }
        // The pet companion can answer questions about this material.
        .companionMaterial(title: material?.title, text: companionText)
        .sheet(isPresented: $showsText) {
            if let material { ExtractedPDFMaterialView(material: material) }
        }
        // The quiz runs full screen in Noor's ChannelQuizFlow: real coins and XP,
        // one attempt, and the result is saved for the tutor.
        .fullScreenCover(isPresented: $showsQuiz) {
            if let quiz {
                // "Start" goes straight to the first question: the Quiz tab already
                // showed the details. ("View Quiz" still opens the details page.)
                ChannelQuizFlow(quiz: quiz, channel: viewModel.channel, student: viewModel.user,
                                startsImmediately: quiz.status() == .open) {
                    showsQuiz = false
                }
            }
        }
    }

    /// What the pet companion reads: the PDF text, or the notes and summary
    /// when the material has no text. Nothing while it's hidden from students.
    private var companionText: String? {
        guard let material, material.isVisibleToStudents() else { return nil }
        if let text = material.extractedText, !text.isEmpty { return text }
        let notes = (material.notes ?? []).map { "\($0.heading)\n" + $0.points.joined(separator: "\n") }
        let summary = (material.summary ?? []).map { "\($0.label)\n\($0.text)" }
        let joined = (summary + notes).joined(separator: "\n\n")
        return joined.isEmpty ? nil : joined
    }

    @ViewBuilder
    private func content(_ material: MaterialModel) -> some View {
        switch tab {
        // Same views the tutor sees, read only (Sprint 3).
        case .notes:
            GeneratedNotesView(notes: .constant(material.notes ?? []))
        case .summary:
            GeneratedSummaryView(summary: .constant(material.summary ?? []))
        case .flashcards:
            GeneratedFlashcardsView(cards: .constant(material.flashcards ?? []))
        case .quiz:
            if let quiz { quizTab(quiz) }
        }
    }

    private func quizTab(_ quiz: QuizModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            QuizScheduleCard(quiz: quiz, channelName: viewModel.channel.name, tutorName: viewModel.channel.tutorName)

            Text(quiz.scheduleText())
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .frame(maxWidth: .infinity)

            Button {
                showsQuiz = true
            } label: {
                Text(quiz.status() == .open ? "Start" : "View Quiz")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: AppTheme.buttonHeight)
                    .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: AppTheme.buttonRadius, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private func textOnly(_ material: MaterialModel) -> some View {
        Text(material.extractedText ?? "")
            .font(.body)
            .foregroundStyle(AppTheme.textPrimary)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
