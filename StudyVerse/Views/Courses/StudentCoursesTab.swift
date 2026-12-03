//
//  StudentCoursesTab.swift
//  StudyVerse
//
//  Owner: Malak
//
//  The student's Courses tab:
//   - header with Profile (left) and + Add course (right)
//   - Courses | Group Quiz switch
//   - Courses: one card per course with its progress
//   - Group Quiz: Noor's GroupQuizView
//
//  Screens pushed from here: Add course, Course detail, Upload Material,
//  Lesson (Notes / Summary / Flashcards / Quiz) and the practice quiz.
//

import SwiftUI

/// Every screen the Courses tab can push.
enum CoursesRoute: Hashable {
    case addCourse
    case course(String)                                  // course id
    case upload(courseId: String, lessonTitle: String?)
    case lesson(String, ContentKind)                     // lesson id, tab to open
    case practiceQuiz(String)                            // lesson id
}

struct StudentCoursesTab: View {
    enum Section: String, CaseIterable, Hashable {
        case courses = "Courses"
        case groupQuiz = "Group Quiz"
    }

    let student: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    @State private var store: CoursesStore
    @State private var path = NavigationPath()
    @State private var section: Section = .courses

    // Noor's Group Quiz screens read these from the environment.
    @StateObject private var groupStore = GroupStore()
    @StateObject private var libraryStore = LibraryStore()
    @StateObject private var playerStore: PlayerStore

    init(student: UserModel,
         onLoggedOut: @escaping () -> Void = {},
         onPasswordChanged: @escaping () -> Void = {}) {
        self.student = student
        self.onLoggedOut = onLoggedOut
        self.onPasswordChanged = onPasswordChanged
        _store = State(initialValue: CoursesStore(student: student))
        let name = student.username.isEmpty ? student.fullName : student.username
        _playerStore = StateObject(wrappedValue: PlayerStore(name: name))
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                header

                PillSwitch(options: Section.allCases, selection: $section) { $0.rawValue }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.bottom, 8)

                switch section {
                case .courses:
                    coursesContent
                case .groupQuiz:
                    GroupQuizView()
                        .environmentObject(groupStore)
                        .environmentObject(libraryStore)
                        .environmentObject(playerStore)
                }
            }
            .studyverseBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: CoursesRoute.self) { route in
                destination(for: route)
                    .navigationBarBackButtonHidden(true)
                    .toolbar(.hidden, for: .navigationBar)
            }
        }
        .environment(store)
        .feedbackBanner($store.banner)
        .onAppear { store.start() }
        .onDisappear { store.stop() }
    }

    @ViewBuilder
    private func destination(for route: CoursesRoute) -> some View {
        switch route {
        case .addCourse:
            AddCourseView(path: $path)
        case .course(let id):
            CourseDetailView(courseId: id, path: $path)
        case .upload(let courseId, let lessonTitle):
            UploadMaterialView(courseId: courseId, lessonTitle: lessonTitle, path: $path)
        case .lesson(let id, let tab):
            LessonView(lessonId: id, startTab: tab, path: $path)
        case .practiceQuiz(let id):
            PracticeQuizView(lessonId: id)
        }
    }

    // MARK: - Header

    private var header: some View {
        ZStack {
            Text("Courses")
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            HStack {
                // Profile is only reachable from here at the moment, so it stays.
                NavigationLink {
                    ProfileView(showsBack: true, onLoggedOut: onLoggedOut, onPasswordChanged: onPasswordChanged)
                        .navigationBarBackButtonHidden(true)
                        .toolbar(.hidden, for: .navigationBar)
                } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.headline)
                        .foregroundStyle(AppTheme.primary)
                        .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                        .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .accessibilityLabel("Profile")

                Spacer()

                if section == .courses {
                    HeaderCircleButton(systemImage: "plus", label: "Add course") {
                        path.append(CoursesRoute.addCourse)
                    }
                }
            }
        }
        .frame(minHeight: AppTheme.minTapSize)
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 25)
        .padding(.bottom, 12)
    }

    // MARK: - Courses list

    @ViewBuilder
    private var coursesContent: some View {
        if store.isLoading {
            Spacer()
            ProgressView().tint(AppTheme.primary)
            Spacer()
        } else if store.courses.isEmpty {
            Spacer()
            EmptyStateCard(systemImage: "books.vertical", title: "No courses yet",
                           message: "Add your first course, then upload a PDF to turn it into notes, flashcards and a quiz.") {
                PrimaryButton(title: "Add Course") { path.append(CoursesRoute.addCourse) }
            }
            .padding(.horizontal, AppTheme.screenPadding)
            Spacer()
        } else {
            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    ForEach(store.courses) { course in
                        if let id = course.id {
                            Button {
                                path.append(CoursesRoute.course(id))
                            } label: {
                                CourseCard(title: course.name, progress: store.completion(ofCourse: id))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
    }
}

#Preview {
    StudentCoursesTab(student: .preview)
}
