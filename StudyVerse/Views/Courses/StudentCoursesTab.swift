//
//  StudentCoursesTab.swift
//  StudyVerse
//
//  Owner: Malak
//
//  The student's Courses tab:
//   - header with Profile (left) and + Add course (right)
//   - Courses | Group Quiz switch
//   - Courses: one card per course the student is in (from the channels
//     they joined, using Dana's StudentChannelViewModel)
//   - Group Quiz: Noor's GroupQuizView
//

import SwiftUI

struct StudentCoursesTab: View {
    enum Section: String, CaseIterable, Hashable {
        case courses = "Courses"
        case groupQuiz = "Group Quiz"
    }

    let student: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    @State private var viewModel: StudentChannelViewModel
    @State private var section: Section = .courses
    @State private var showsAddCourse = false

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
        _viewModel = State(initialValue: StudentChannelViewModel(student: student))
        let name = student.username.isEmpty ? student.fullName : student.username
        _playerStore = StateObject(wrappedValue: PlayerStore(name: name))
    }

    var body: some View {
        NavigationStack {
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
            .feedbackBanner($viewModel.banner)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { viewModel.startListening() }
            .onDisappear { viewModel.stopListening() }
            .navigationDestination(isPresented: $showsAddCourse) {
                AddCourseView(student: student,
                              joinedChannelIds: Set(viewModel.channels.compactMap(\.id))) { message in
                    viewModel.banner = message
                }
            }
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
                    headerIcon("person.crop.circle")
                }
                .accessibilityLabel("Profile")

                Spacer()

                if section == .courses {
                    HeaderCircleButton(systemImage: "plus", label: "Add course") {
                        showsAddCourse = true
                    }
                }
            }
        }
        .frame(minHeight: AppTheme.minTapSize)
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 25)
        .padding(.bottom, 12)
    }

    private func headerIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.headline)
            .foregroundStyle(AppTheme.primary)
            .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
            .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Courses list

    @ViewBuilder
    private var coursesContent: some View {
        if viewModel.isLoading {
            Spacer()
            ProgressView().tint(AppTheme.primary)
            Spacer()
        } else if viewModel.courseGroups.isEmpty {
            Spacer()
            EmptyStateCard(systemImage: "books.vertical", title: "No courses yet",
                           message: "Add a course with the code your tutor shared, or browse the courses.") {
                PrimaryButton(title: "Add Course") { showsAddCourse = true }
            }
            .padding(.horizontal, AppTheme.screenPadding)
            Spacer()
        } else {
            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    ForEach(viewModel.courseGroups) { course in
                        NavigationLink {
                            CourseDetailView(course: course, student: student)
                        } label: {
                            CourseCard(title: course.name,
                                       progress: 0,                  // TODO: lesson progress (step 6)
                                       quizText: "No quiz scheduled", // TODO: next quiz (waiting on Noor)
                                       channelCount: course.channels.count)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 110)                // room for the floating navbar
            }
        }
    }
}

#Preview {
    StudentCoursesTab(student: .preview)
}
