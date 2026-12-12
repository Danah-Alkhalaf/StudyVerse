//
//  AddCourseView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  The + on the Courses tab. Course name (required), Lesson (optional) and
//  Description (optional). If a lesson name is given, Upload Material opens
//  next so the student can add its PDF.
//

import SwiftUI

struct AddCourseView: View {
    @Environment(CoursesStore.self) private var store
    @Binding var path: NavigationPath

    @State private var name = ""
    @State private var lesson = ""
    @State private var details = ""
    @State private var showsErrors = false
    @State private var isSaving = false
    @State private var saveError: String?

    private var nameError: String? {
        guard showsErrors else { return nil }
        if name.trimmingCharacters(in: .whitespaces).isEmpty { return "Enter a course name." }
        return saveError
    }

    var body: some View {
        VStack(spacing: 0) {
            CourseBackHeader(title: "Add course")

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    InputField(label: "Course name", placeholder: "e.g. Database Systems",
                               text: $name, error: nameError, capitalization: .words)

                    VStack(alignment: .leading, spacing: 6) {
                        InputField(label: "Lesson (optional)", placeholder: "e.g. Normalization",
                                   text: $lesson, capitalization: .sentences)
                        Text("You'll upload this lesson's PDF next.")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                    }

                    InputField(label: "Description (optional)", placeholder: "Add your description…",
                               text: $details, capitalization: .sentences)
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, AppTheme.spacing)
            }
            .scrollDismissesKeyboard(.interactively)

            PrimaryButton(title: "Add", isLoading: isSaving) { add() }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, AppTheme.spacing)
        }
        .studyverseBackground()
        .hidesFloatingTabBar()          // the Add button sits at the bottom
        .onChange(of: name) { _, _ in saveError = nil }
    }

    private func add() {
        showsErrors = true
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty, !isSaving else { return }
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                let id = try await store.addCourse(name: name, description: details)
                let lessonTitle = lesson.trimmingCharacters(in: .whitespacesAndNewlines)
                store.banner = .success("Course added", name.trimmingCharacters(in: .whitespaces))
                // Replace this screen with the new course (and its upload, if a lesson was named).
                path.removeLast()
                path.append(CoursesRoute.course(id))
                if !lessonTitle.isEmpty {
                    path.append(CoursesRoute.upload(courseId: id, lessonTitle: lessonTitle))
                }
            } catch {
                saveError = error.localizedDescription
            }
        }
    }
}
