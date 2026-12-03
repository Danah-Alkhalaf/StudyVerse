//
//  TutorCoursesView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The tutor's Courses tab: every course with its channels.
//  The + button opens CreateChannelView.
//

import SwiftUI

struct TutorCoursesView: View {
    @State private var viewModel: ChannelViewModel
    let tutor: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    init(tutor: UserModel,
         onLoggedOut: @escaping () -> Void = {},
         onPasswordChanged: @escaping () -> Void = {}) {
        self.tutor = tutor
        self.onLoggedOut = onLoggedOut
        self.onPasswordChanged = onPasswordChanged
        _viewModel = State(initialValue: ChannelViewModel(tutor: tutor))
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
                            CreateChannelView(viewModel: viewModel)
                        } label: {
                            headerIcon("plus")
                        }
                        .accessibilityLabel("Create channel")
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
            .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            Spacer()
            ProgressView().tint(AppTheme.primary)
            Spacer()
        } else if viewModel.courses.isEmpty {
            Spacer()
            EmptyStateCard(systemImage: "books.vertical", title: "No courses yet",
                           message: "Create a channel to start sharing material with your students.") {
                NavigationLink {
                    CreateChannelView(viewModel: viewModel)
                } label: {
                    Text("Create Channel")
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
                VStack(spacing: 20) {
                    ForEach(viewModel.courses) { course in
                        courseSection(course)
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, AppTheme.spacing)
                .padding(.bottom, 80)           // room for the floating tab bar
            }
        }
    }

    private func courseSection(_ course: CourseModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: course.title)

            let items = viewModel.channels(in: course)
            if items.isEmpty {
                Text("No channels in this course yet.")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                ForEach(items) { channel in
                    NavigationLink {
                        ChannelDashboardView(channel: channel, tutor: tutor)
                    } label: {
                        ChannelRow(channel: channel)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
