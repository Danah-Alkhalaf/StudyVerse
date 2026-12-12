//
//  LessonView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  One lesson with a tab for each generated part:
//  Notes | Summary | Flashcards | Quiz.
//  Progress is saved automatically:
//   - Notes / Summary: done when the student scrolls to the end
//   - Flashcards: how many cards they got through (FlashcardsView)
//   - Quiz: answers in the practice quiz (PracticeQuizView)
//

import SwiftUI

struct LessonView: View {
    @Environment(CoursesStore.self) private var store
    let lessonId: String
    @Binding var path: NavigationPath
    @State private var tab: ContentKind
    @State private var creating: ContentKind?
    @State private var createError: String?

    init(lessonId: String, startTab: ContentKind, path: Binding<NavigationPath>) {
        self.lessonId = lessonId
        _path = path
        _tab = State(initialValue: startTab)
    }

    var body: some View {
        if let lesson = store.lesson(id: lessonId) {
            VStack(spacing: 0) {
                CourseBackHeader(title: lesson.title, subtitle: subtitle(for: lesson))

                if lesson.availableKinds.count > 1 {
                    PillSwitch(options: lesson.availableKinds, selection: $tab) { $0.title }
                        .padding(.horizontal, AppTheme.screenPadding)
                        .padding(.bottom, 10)
                }

                createMoreRow(for: lesson)

                if lesson.isSampleContent {
                    Label("Sample material. AI-generated material is coming soon.", systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, AppTheme.screenPadding)
                        .padding(.bottom, 8)
                }

                content(for: lesson)
            }
            .studyverseBackground()
            .hidesFloatingTabBar()
            .onAppear {
                if !lesson.has(tab), let first = lesson.availableKinds.first { tab = first }
                store.updateProgress(of: lessonId) { $0.opened = true }
            }
        } else {
            ProgressView()
                .tint(AppTheme.primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .studyverseBackground()
        }
    }

    // MARK: - Create more

    /// "Create more: [Summary] [Quiz]" for parts the lesson doesn't have yet.
    @ViewBuilder
    private func createMoreRow(for lesson: LessonModel) -> some View {
        let missing = ContentKind.allCases.filter { !lesson.has($0) }
        if !missing.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("Create more:")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                    ForEach(missing) { kind in
                        Button {
                            createMore(kind)
                        } label: {
                            HStack(spacing: 4) {
                                if creating == kind {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    Image(systemName: "plus").font(.caption2.bold())
                                }
                                Text(kind.title)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 32)
                            .background(Color.white, in: Capsule())
                            .overlay(Capsule().strokeBorder(AppTheme.primary.opacity(0.25)))
                        }
                        .buttonStyle(.plain)
                        .disabled(creating != nil)
                        .accessibilityLabel("Create \(kind.title)")
                    }
                    Spacer(minLength: 0)
                }
                if creating != nil {
                    Text("Gemini is working on it. This can take up to a minute.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                if let createError {
                    Label(createError, systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(AppTheme.error)
                }
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 10)
        }
    }

    private func createMore(_ kind: ContentKind) {
        creating = kind
        createError = nil
        Task {
            defer { creating = nil }
            do {
                try await store.createMore(kind, for: lessonId)
                tab = kind                                  // open the new part
            } catch {
                createError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }

    private func subtitle(for lesson: LessonModel) -> String {
        let course = store.course(id: lesson.courseId)?.name ?? ""
        return course.isEmpty ? "Your upload" : "\(course) · Your upload"
    }

    @ViewBuilder
    private func content(for lesson: LessonModel) -> some View {
        switch tab {
        case .notes:
            NotesTab(lesson: lesson) {
                store.updateProgress(of: lessonId) { $0.notesDone = true }
            }
        case .summary:
            SummaryTab(lesson: lesson) {
                store.updateProgress(of: lessonId) { $0.summaryDone = true }
            }
        case .flashcards:
            FlashcardsView(lesson: lesson) { seen in
                store.updateProgress(of: lessonId) { $0.flashcardsSeen = max($0.flashcardsSeen, seen) }
            }
            .id(lessonId)          // keeps its place while the lesson updates
        case .quiz:
            QuizOverviewTab(lesson: lesson) {
                path.append(CoursesRoute.practiceQuiz(lessonId))
            }
        }
    }
}

// MARK: - Notes

private struct NotesTab: View {
    let lesson: LessonModel
    var onReachedEnd: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CourseInfoChip(text: "Notes · \(lesson.notes.count) item\(lesson.notes.count == 1 ? "" : "s")")
                    Spacer()
                    if lesson.progress.notesDone { DoneMark() }
                }

                ForEach(lesson.notes) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.heading)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(Array(section.points.enumerated()), id: \.offset) { _, point in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("•").accessibilityHidden(true)
                                Text(point)
                            }
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textPrimary)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }

                EndOfContentMarker(onReached: onReachedEnd)
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 24)
        }
    }
}

// MARK: - Summary

private struct SummaryTab: View {
    let lesson: LessonModel
    var onReachedEnd: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    CourseInfoChip(text: "Summary")
                    Spacer()
                    if lesson.progress.summaryDone { DoneMark() }
                }
                .padding(.bottom, 8)

                ForEach(Array(lesson.summary.enumerated()), id: \.element.id) { index, section in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Capsule()
                                .fill(AppTheme.primary)
                                .frame(width: 4, height: 16)
                                .accessibilityHidden(true)
                            Text(section.label.capitalized)
                                .font(.headline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .accessibilityAddTraits(.isHeader)
                        }
                        JustifiedText(text: section.text)
                    }
                    .padding(.vertical, 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .bottom) {
                        if index < lesson.summary.count - 1 { ReadingDivider() }
                    }
                }

                EndOfContentMarker(onReached: onReachedEnd)
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 32)
        }
    }
}

/// Thin line between topics.
private struct ReadingDivider: View {
    var body: some View {
        Rectangle()
            .fill(AppTheme.primary.opacity(0.1))
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

// MARK: - Quiz overview

private struct QuizOverviewTab: View {
    let lesson: LessonModel
    var onStart: () -> Void

    var body: some View {
        ScrollView {
            if let quiz = lesson.quiz {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Practice Quiz")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(bestScoreText)
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)

                    HStack(spacing: 8) {
                        CourseInfoChip(text: "\(quiz.questions.count) questions")
                        CourseInfoChip(text: "\(quiz.minutes) min")
                        CourseInfoChip(text: "\(quiz.xpReward) XP")
                    }

                    Button(action: onStart) {
                        Text("Start Practice")
                            .font(.subheadline.bold())
                            .foregroundStyle(AppTheme.primary)
                            .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                            .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
                .padding(16)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
                .padding(.horizontal, AppTheme.screenPadding)
            }
        }
    }

    private var bestScoreText: String {
        if let best = lesson.progress.bestScore { return "Made from this lesson · Best score \(best)%" }
        return "Made from this lesson · Not taken yet"
    }
}

// MARK: - Shared bits

/// Invisible line at the end of the content; reaching it marks the part as read.
struct EndOfContentMarker: View {
    var onReached: () -> Void
    var body: some View {
        Color.clear
            .frame(height: 1)
            .onAppear(perform: onReached)
            .accessibilityHidden(true)
    }
}

struct DoneMark: View {
    var body: some View {
        Label("Done", systemImage: "checkmark.circle.fill")
            .font(.caption.bold())
            .foregroundStyle(AppTheme.success)
    }
}
