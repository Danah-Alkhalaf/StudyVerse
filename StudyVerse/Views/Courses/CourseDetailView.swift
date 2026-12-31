//
//  CourseDetailView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  One course: lesson count, progress, Upload Material, and its lessons.
//  Each lesson card shows its status (New / % done / Done) and the material
//  that was generated; tapping a chip opens that part of the lesson.
//  The ••• menus rename or delete the course and its lessons.
//

import SwiftUI

struct CourseDetailView: View {
    @Environment(CoursesStore.self) private var store
    let courseId: String
    @Binding var path: NavigationPath

    @State private var renameTarget: RenameTarget?
    @State private var confirmDeleteCourse = false
    @State private var lessonToDelete: LessonModel?
    @State private var confirmDeleteLesson = false

    var body: some View {
        let course = store.course(id: courseId)
        let lessons = store.lessons(in: courseId)
        let percent = Int((store.completion(ofCourse: courseId) * 100).rounded())

        VStack(spacing: 0) {
            CourseBackHeader(title: course?.name ?? "Course",
                             subtitle: "\(lessons.count) lesson\(lessons.count == 1 ? "" : "s") · \(percent)% complete",
                             trailing: AnyView(courseMenu(name: course?.name ?? "")))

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
                                LessonCard(lesson: lesson,
                                           onOpen: { kind in path.append(CoursesRoute.lesson(id, kind)) },
                                           onRename: { renameTarget = .lesson(id: id, name: lesson.title) },
                                           onDelete: {
                                               lessonToDelete = lesson
                                               confirmDeleteLesson = true
                                           })
                            }
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.top, 4)
                .padding(.bottom, 88)                    // so the last lesson scrolls clear of the pet button
            }
        }
        .studyverseBackground()
        .sheet(item: $renameTarget) { target in
            RenameSheet(target: target) { newName in
                switch target {
                case .course(let id, _): try await store.renameCourse(id: id, to: newName)
                case .lesson(let id, _): try await store.renameLesson(id: id, to: newName)
                }
            }
        }
        .studyPopup(isPresented: $confirmDeleteCourse,
                    icon: "trash",
                    title: "Delete \(course?.name ?? "this course")?",
                    message: deleteCourseMessage(lessonCount: lessons.count),
                    actionTitle: "Delete") {
            if !path.isEmpty { path.removeLast() }      // back to the courses list
            Task { await store.deleteCourse(id: courseId) }
        }
        .studyPopup(isPresented: $confirmDeleteLesson,
                    icon: "trash",
                    title: "Delete \(lessonToDelete?.title ?? "this lesson")?",
                    message: "Its notes, summary, flashcards and quiz will be deleted. This cannot be undone.",
                    actionTitle: "Delete") {
            guard let id = lessonToDelete?.id else { return }
            Task { await store.deleteLesson(id: id) }
        }
    }

    private func deleteCourseMessage(lessonCount: Int) -> String {
        guard lessonCount > 0 else { return "This cannot be undone." }
        let what = lessonCount == 1 ? "its lesson" : "its \(lessonCount) lessons"
        return "This also deletes \(what), with all the notes, flashcards and quizzes. This cannot be undone."
    }

    private func courseMenu(name: String) -> some View {
        Menu {
            Button { renameTarget = .course(id: courseId, name: name) } label: {
                Label("Rename course", systemImage: "pencil")
            }
            Button(role: .destructive) { confirmDeleteCourse = true } label: {
                Label("Delete course", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline)
                .foregroundStyle(AppTheme.primary)
                .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                .background(AppTheme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .accessibilityLabel("Course options")
    }
}

/// One lesson in Course detail.
struct LessonCard: View {
    let lesson: LessonModel
    var onOpen: (ContentKind) -> Void
    var onRename: () -> Void
    var onDelete: () -> Void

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
            HStack(spacing: 4) {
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
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityValue(status.text)

                Menu {
                    Button(action: onRename) { Label("Rename lesson", systemImage: "pencil") }
                    Button(role: .destructive, action: onDelete) { Label("Delete lesson", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)
                        .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Options for \(lesson.title)")
            }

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
