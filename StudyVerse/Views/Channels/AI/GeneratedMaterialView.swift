//
//  GeneratedMaterialView.swift
//  StudyVerse
//
//  Tutor: review what Gemini made, in tabs (Notes | Summary | Cards | Quiz).
//  Bottom bar: Edit · Save · Assign to Channel.
//  Edits stay local until Save. The ⋯ menu regenerates the current tab.
//

import SwiftUI

struct GeneratedMaterialView: View {
    @Bindable var viewModel: LessonMaterialViewModel
    @State private var tab: ContentKind
    @State private var isEditing = false
    @State private var confirmsRegenerate = false
    @State private var goesToAssign = false
    @State private var showsPreview = false
    @State private var showsResults = false
    /// The pet companion (TutorMainTabView); knows this PDF while the screen is open.
    @Environment(CompanionViewModel.self) private var companion: CompanionViewModel?

    // Local copies the tutor edits.
    @State private var notes: [NoteSection] = []
    @State private var summary: [SummarySection] = []
    @State private var cards: [Flashcard] = []
    @State private var questions: [QuestionModel] = []

    init(viewModel: LessonMaterialViewModel, startTab: ContentKind = .notes) {
        self.viewModel = viewModel
        _tab = State(initialValue: startTab)
    }

    private var material: MaterialModel? { viewModel.material }

    /// The quiz tab is assigned when the quiz is scheduled; the others when anything is shared.
    private var isTabAssigned: Bool {
        tab == .quiz ? viewModel.quiz != nil : !(material?.sharing?.isEmpty ?? true)
    }

    private var hasChanges: Bool {
        guard let material else { return false }
        return notes != (material.notes ?? [])
            || summary != (material.summary ?? [])
            || cards != (material.flashcards ?? [])
            || questions != (material.quizQuestions ?? [])
    }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: "Generated Material") {
                Menu {
                    Button("Regenerate \(tab.title.lowercased())", systemImage: "arrow.clockwise") {
                        confirmsRegenerate = true
                    }
                    .disabled(viewModel.status(of: tab) == .generating)

                    if let companion {
                        Button("Ask \(companion.petName) about this PDF", systemImage: "pawprint") {
                            companion.isChatOpen = true
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)
                        .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                        .background(AppTheme.surface.opacity(0.7), in: Circle())
                }
                .accessibilityLabel("More options")
            }

            PillSwitch(options: ContentKind.allCases, selection: $tab) { $0.tabTitle }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    content
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)

            bottomBar
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()
        // The preview opens full screen, so the tab bar can't cover its button.
        .fullScreenCover(isPresented: $showsPreview) {
            if let quiz = viewModel.quiz {
                NavigationStack {
                    QuizDetailsView(quiz: quiz, channelName: viewModel.channel.name,
                                    tutorName: viewModel.channel.tutorName, canStart: false)
                        .navigationBarBackButtonHidden(true)
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
        }
        .onAppear(perform: loadDrafts)
        .onChange(of: material) { _, _ in
            if !isEditing { loadDrafts() }
        }
        .companionMaterial(title: material?.title, text: material?.extractedText)
        // Noor's results screen: who submitted, scores and the hardest questions.
        .navigationDestination(isPresented: $showsResults) {
            if let quiz = viewModel.quiz {
                ChannelQuizResultsView(quiz: quiz, channel: viewModel.channel,
                                       members: viewModel.channelVM.members)
            }
        }
        .navigationDestination(isPresented: $goesToAssign) {
            if tab == .quiz {
                AssignQuizView(viewModel: viewModel)
            } else {
                AssignMaterialView(viewModel: viewModel)
            }
        }
        .alert("Regenerate the \(tab.title.lowercased())?", isPresented: $confirmsRegenerate) {
            Button("Cancel", role: .cancel) {}
            Button("Regenerate", role: .destructive) {
                isEditing = false
                Task { await viewModel.generate(tab) }
            }
        } message: {
            Text("Gemini will write a new version and replace the current one, including your edits.")
        }
    }

    private func loadDrafts() {
        notes = material?.notes ?? []
        summary = material?.summary ?? []
        cards = material?.flashcards ?? []
        questions = material?.quizQuestions ?? []
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch viewModel.status(of: tab) {
        case .generating:
            VStack(spacing: 12) {
                ProgressView().tint(AppTheme.primary)
                Text("Gemini is writing the \(tab.title.lowercased())…")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 60)

        case .failed(let message):
            EmptyStateCard(systemImage: "exclamationmark.triangle", title: "Couldn't generate the \(tab.title.lowercased())",
                           message: message) {
                SecondaryButton(title: "Try again") { Task { await viewModel.generate(tab) } }
            }

        case .notStarted:
            EmptyStateCard(systemImage: tab.icon, title: "No \(tab.title.lowercased()) yet",
                           message: "Generate it from this PDF with Gemini.") {
                PrimaryButton(title: "Generate \(tab.title)") { Task { await viewModel.generate(tab) } }
            }

        case .ready:
            readyContent
        }
    }

    /// Sprint 3: each tab is its own view (GeneratedNotesView, GeneratedSummaryView,
    /// GeneratedFlashcardsView, GeneratedQuizView), shared with the student screen.
    @ViewBuilder
    private var readyContent: some View {
        switch tab {
        case .notes:
            GeneratedNotesView(notes: $notes, isEditing: isEditing)
        case .summary:
            GeneratedSummaryView(summary: $summary, isEditing: isEditing)
        case .flashcards:
            GeneratedFlashcardsView(cards: $cards, isEditing: isEditing)
        case .quiz:
            if let quiz = viewModel.quiz { assignedQuizBanner(quiz) }
            GeneratedQuizView(questions: $questions,
                              isEditing: isEditing,
                              questionCount: $viewModel.quizQuestionCount,
                              level: $viewModel.quizLevel,
                              onGenerate: { confirmsRegenerate = true })
        }
    }

    private func assignedQuizBanner(_ quiz: QuizModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Assigned to \(viewModel.channel.name)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("\(quiz.status().label) · \(quiz.scheduleText())")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                if quiz.status() != .scheduled {
                    Text("Edits here won't change the live quiz.")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            HStack(spacing: 10) {
                // Results: who submitted, scores, ranking and the hardest questions.
                Button {
                    showsResults = true
                } label: {
                    Label("Results", systemImage: "chart.bar.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                        .background(AppTheme.primary, in: Capsule())
                }
                .accessibilityHint("Shows who submitted and their scores")

                Button {
                    showsPreview = true
                } label: {
                    Label("Preview", systemImage: "eye")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.primary)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                        .background(AppTheme.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(AppTheme.primary.opacity(0.25), lineWidth: 1))
                }
                .accessibilityHint("Shows the quiz the way students see it")
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 10) {
            barButton(isEditing ? "Done" : "Edit", style: .light) {
                withAnimation { isEditing.toggle() }
            }
            .disabled(viewModel.status(of: tab) != .ready)

            barButton("Save", style: .light, isLoading: viewModel.isSaving) {
                Task {
                    if let saved = await viewModel.saveEdits(notes: notes, summary: summary,
                                                             flashcards: cards, questions: questions) {
                        // Show exactly what was saved (empty cards, points and questions are removed).
                        notes = saved.notes ?? notes
                        summary = saved.summary ?? summary
                        cards = saved.flashcards ?? cards
                        questions = saved.quizQuestions ?? questions
                        isEditing = false
                    }
                }
            }
            .disabled(!hasChanges)

            barButton(isTabAssigned ? "Edit Assignment" : "Assign to Channel", style: .dark) {
                if hasChanges {
                    viewModel.banner = .error("Save your changes first")
                } else {
                    goesToAssign = true
                }
            }
            .disabled(tab == .quiz ? material?.has(.quiz) != true : material == nil)
        }
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(.ultraThinMaterial)
    }

    private enum BarStyle { case light, dark }

    private func barButton(_ title: String, style: BarStyle, isLoading: Bool = false,
                           action: @escaping () -> Void) -> some View {
        BarButton(title: title, isDark: style == .dark, isLoading: isLoading, action: action)
    }
}

private struct BarButton: View {
    let title: String
    let isDark: Bool
    let isLoading: Bool
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).fixedSize().opacity(isLoading ? 0 : 1)
                if isLoading { ProgressView().tint(isDark ? .white : AppTheme.primary) }
            }
            .font(.subheadline.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(isDark ? Color.white : AppTheme.primary)
            .padding(.horizontal, 14)
            .frame(maxWidth: isDark ? .infinity : nil, minHeight: AppTheme.buttonHeight)
            .background(isDark ? AppTheme.primary : AppTheme.card,
                        in: RoundedRectangle(cornerRadius: AppTheme.buttonRadius, style: .continuous))
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
    }
}
