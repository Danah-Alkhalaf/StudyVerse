//
//  StudentCoursesView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The student's Courses tab. Each course shows
//   - the student's own AI-generated material (coming with the AI sprint), and
//   - the tutor channels they joined, which hold the tutor's material.
//

import SwiftUI

struct StudentCoursesView: View {
    @State private var viewModel: StudentChannelViewModel
    let student: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    init(student: UserModel,
         onLoggedOut: @escaping () -> Void = {},
         onPasswordChanged: @escaping () -> Void = {}) {
        self.student = student
        self.onLoggedOut = onLoggedOut
        self.onPasswordChanged = onPasswordChanged
        _viewModel = State(initialValue: StudentChannelViewModel(student: student))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScreenHeader(title: "My Courses") {
                    HStack(spacing: 8) {
                        NavigationLink {
                            ProfileView(showsBack: true, onLoggedOut: onLoggedOut, onPasswordChanged: onPasswordChanged)
                                .navigationBarBackButtonHidden(true)
                                .toolbar(.hidden, for: .navigationBar)
                        } label: {
                            headerIcon("person.crop.circle")
                        }
                        .accessibilityLabel("Profile")

                        NavigationLink {
                            JoinChannelView(viewModel: viewModel)
                        } label: {
                            headerIcon("plus")
                        }
                        .accessibilityLabel("Join a channel")
                    }
                }
                content
            }
            .studyverseBackground()
            .feedbackBanner($viewModel.banner)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { viewModel.startListening() }
            .onDisappear { viewModel.stopListening() }
        }
    }

    private func headerIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.headline)
            .foregroundStyle(AppTheme.primary)
            .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
            .background(AppTheme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            Spacer()
            ProgressView().tint(AppTheme.primary)
            Spacer()
        } else if viewModel.courseGroups.isEmpty {
            Spacer()
            EmptyStateCard(systemImage: "books.vertical", title: "No courses yet",
                           message: "Join your tutor's channel with a join code to see your courses.") {
                NavigationLink {
                    JoinChannelView(viewModel: viewModel)
                } label: {
                    Text("Join a Channel")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.buttonHeight)
                        .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: AppTheme.buttonRadius, style: .continuous))
                }
            }
            .padding(.horizontal, AppTheme.screenPadding)
            Spacer()
        } else {
            ScrollView {
                VStack(spacing: 24) {
                    ForEach(viewModel.courseGroups) { group in
                        courseSection(group)
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, AppTheme.spacing)
                .padding(.bottom, 80)
            }
        }
    }

    private func courseSection(_ group: CourseGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            CourseSectionHeader(name: group.name, code: group.code, channelCount: group.channels.count)

            // Student's own generated material: filled in during the AI sprint.
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 44, height: 44)
                    .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("My generated material").font(.headline).foregroundStyle(AppTheme.textPrimary)
                    Text("AI notes and quizzes will appear here.")
                        .font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(AppTheme.card.opacity(0.6), in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
            .accessibilityElement(children: .combine)

            VStack(spacing: 0) {
                ForEach(group.channels) { channel in
                    NavigationLink {
                        StudentChannelDashboardView(channel: channel, student: student)
                    } label: {
                        ChannelRow(channel: channel, showsTutor: true, showsCourse: false)
                    }
                    .buttonStyle(ChannelRowButtonStyle())
                }
            }
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }
}
