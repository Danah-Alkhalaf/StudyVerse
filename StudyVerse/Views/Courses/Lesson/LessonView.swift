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
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    CourseInfoChip(text: "Summary")
                    Spacer()
                    if lesson.progress.summaryDone { DoneMark() }
                }

                ForEach(lesson.summary) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.label.uppercased())
                            .font(.caption.bold())
                            .tracking(0.6)
                            .foregroundStyle(AppTheme.textSecondary)
                            .accessibilityAddTraits(.isHeader)
                        Text(section.text)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textPrimary)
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

                    Text("Hints cost \(PracticeQuiz.hintCost) XP each. The quiz ends when the timer runs out.")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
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
