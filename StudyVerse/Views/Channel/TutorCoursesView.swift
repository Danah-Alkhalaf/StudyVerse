//
//  TutorCoursesView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The tutor's Channels tab: every course with its channels.
//  - Search filters by course name or code, channel name, or join code.
//  - Each course is one rounded group; tap a channel to open it, or touch and
//    hold it to copy or share its join code.
//  The + button opens CreateChannelView. (Profile is opened from Home.)
//

import SwiftUI

struct TutorCoursesView: View {
    @State private var viewModel: ChannelViewModel
    @State private var search = ""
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
                ScreenHeader(title: "Channels") {
                    NavigationLink {
                        CreateChannelView(viewModel: viewModel)
                    } label: {
                        headerIcon("plus")
                    }
                    .accessibilityLabel("Create channel")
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

    // MARK: - Search

    /// A course matching the search keeps all its channels; otherwise only the
    /// channels that match are shown, and courses with none are hidden.
    private var visibleCourses: [(course: CourseModel, channels: [ChannelModel])] {
        viewModel.courses.compactMap { course in
            let channels = viewModel.channels(in: course)
            if channelSearchMatches(search, course.name, course.code) { return (course, channels) }
            let matching = channels.filter { channelSearchMatches(search, $0.name, $0.joinCode) }
            return matching.isEmpty ? nil : (course, matching)
        }
    }

    private var channelCount: Int {
        viewModel.courses.reduce(0) { $0 + viewModel.channels(in: $1).count }
    }

    // MARK: - Content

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
            ChannelSearchField(placeholder: "Search courses, channels or codes", text: $search)
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 8)

            let courses = visibleCourses
            if courses.isEmpty {
                ContentUnavailableView.search(text: search)
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        if search.isEmpty {
                            Text("\(viewModel.courses.count) course\(viewModel.courses.count == 1 ? "" : "s") · \(channelCount) channel\(channelCount == 1 ? "" : "s")")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.textSecondary)
                                .padding(.horizontal, 4)
                        }
                        ForEach(courses, id: \.course.id) { item in
                            ChannelGroupSection(name: item.course.name, code: item.course.code,
                                                channels: item.channels) { channel in
                                channelLink(channel)
                            }
                        }
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.vertical, 8)
                    .padding(.bottom, 88)           // so the last channel scrolls clear of the pet button
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
    }

    private func channelLink(_ channel: ChannelModel) -> some View {
        NavigationLink {
            ChannelDashboardView(channel: channel, tutor: tutor)
        } label: {
            ChannelRow(channel: channel, showsCourse: false, showsJoinCode: true)
        }
        .buttonStyle(ChannelRowButtonStyle())
        .contextMenu {
            if !channel.isArchived {
                Button {
                    UIPasteboard.general.string = channel.joinCode
                } label: {
                    Label("Copy Join Code", systemImage: "doc.on.doc")
                }
                ShareLink(item: "Join my StudyVerse channel with the code \(channel.joinCode)") {
                    Label("Share Join Code", systemImage: "square.and.arrow.up")
                }
            }
        }
    }
}
