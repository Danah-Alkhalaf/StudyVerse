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
    @StateObject private var playerStore: PlayerStore

    init(viewModel: ChannelDetailViewModel, materialId: String) {
        self.viewModel = viewModel
        self.materialId = materialId
        let student = viewModel.user
        _playerStore = StateObject(wrappedValue: PlayerStore(name: student.username.isEmpty ? student.fullName : student.username))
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
        .sheet(isPresented: $showsText) {
            if let material { ExtractedPDFMaterialView(material: material) }
        }
        // The quiz runs in its own full-screen NavigationStack, so every quiz
        // screen (details, questions, results) gets the PlayerStore it needs.
        .fullScreenCover(isPresented: $showsQuiz) {
            if let quiz {
                NavigationStack {
                    QuizDetailsView(quiz: quiz, channelName: viewModel.channel.name, tutorName: viewModel.channel.tutorName)
                        .navigationBarBackButtonHidden(true)
                        .toolbar(.hidden, for: .navigationBar)
                }
                .environmentObject(playerStore)
                .environment(\.exitQuizFlow, ExitQuizFlowAction { showsQuiz = false })
            }
        }
    }

    @ViewBuilder
    private func content(_ material: MaterialModel) -> some View {
        switch tab {
        case .notes:
            CourseInfoChip(text: "AI generated · \(material.countText(of: .notes))", style: .yellow)
            NotesListView(notes: material.notes ?? [])
        case .summary:
            CourseInfoChip(text: "AI generated summary", style: .yellow)
            SummaryListView(summary: material.summary ?? [])
        case .flashcards:
            CourseInfoChip(text: "AI generated · \(material.countText(of: .flashcards))", style: .yellow)
            FlashcardDeckView(cards: material.flashcards ?? [])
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
