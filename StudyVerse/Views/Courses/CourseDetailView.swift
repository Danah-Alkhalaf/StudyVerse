//
//  CourseDetailView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  One course: lesson count, progress, Upload Material, and its lessons.
//  Each lesson card shows its status (New / % done / Done) and the material
//  that was generated; tapping a chip opens that part of the lesson.
//

import SwiftUI

struct CourseDetailView: View {
    @Environment(CoursesStore.self) private var store
    let courseId: String
    @Binding var path: NavigationPath

    var body: some View {
        let course = store.course(id: courseId)
        let lessons = store.lessons(in: courseId)
        let percent = Int((store.completion(ofCourse: courseId) * 100).rounded())

        VStack(spacing: 0) {
            CourseBackHeader(title: course?.name ?? "Course",
                             subtitle: "\(lessons.count) lesson\(lessons.count == 1 ? "" : "s") · \(percent)% complete")

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    CourseProgressBar(value: store.completion(ofCourse: courseId))

                    if let details = course?.description, !details.isEmpty {
                        Text(details)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    PrimaryButton(title: "Upload Material") {
                        path.append(CoursesRoute.upload(courseId: courseId, lessonTitle: nil))
                    }

                    CourseSectionTitle(text: "Lessons")
                        .padding(.top, 4)

                    if lessons.isEmpty {
                        EmptyStateCard(systemImage: "doc.text", title: "No lessons yet",
                                       message: "Upload a PDF and choose what to create. It becomes your first lesson.") {
                            EmptyView()
                        }
                    } else {
                        ForEach(lessons) { lesson in
                            if let id = lesson.id {
                                LessonCard(lesson: lesson) { kind in
                                    path.append(CoursesRoute.lesson(id, kind))
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
        }
        .studyverseBackground()
    }
}

/// One lesson in Course detail.
struct LessonCard: View {
    let lesson: LessonModel
    var onOpen: (ContentKind) -> Void

    private var dateText: String {
        guard let date = lesson.createdAt else { return "Uploaded just now" }
        return "Uploaded " + date.formatted(.dateTime.month(.abbreviated).day())
    }

    private var status: (text: String, style: CourseInfoChip.Style) {
        if !lesson.progress.opened { return ("New", .dark) }
        if lesson.isDone { return ("Done", .yellow) }
        return ("\(Int((lesson.completion * 100).rounded()))% done", .yellow)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                if let first = lesson.availableKinds.first { onOpen(first) }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "doc.text")
                        .font(.title3)
                        .foregroundStyle(AppTheme.primary)
                        .frame(width: 52, height: 52)
                        .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(lesson.title)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .multilineTextAlignment(.leading)
                        Text("\(dateText) · \(lesson.pageCount) page\(lesson.pageCount == 1 ? "" : "s")")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppTheme.primary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityValue(status.text)

            ChipFlowLayout {
                CourseInfoChip(text: status.text, style: status.style)
                    .accessibilityLabel("Status: \(status.text)")
                ForEach(lesson.availableKinds) { kind in
                    Button { onOpen(kind) } label: {
                        CourseInfoChip(text: kind.title)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open \(kind.title)")
                }
            }
        }
        .padding(16)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }
}
