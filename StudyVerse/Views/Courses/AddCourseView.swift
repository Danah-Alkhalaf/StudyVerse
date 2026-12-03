//
//  AddCourseView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Opened by the + on the Courses tab. The student adds a course with the
//  join code from their tutor, or by browsing, then confirms in the
//  preview sheet (CoursePreviewSheet).
//

import SwiftUI

struct AddCourseView: View {
    @State private var viewModel: AddCourseViewModel
    @Environment(\.dismiss) private var dismiss
    var onJoined: (FeedbackMessage) -> Void

    init(student: UserModel,
         joinedChannelIds: Set<String>,
         onJoined: @escaping (FeedbackMessage) -> Void = { _ in }) {
        _viewModel = State(initialValue: AddCourseViewModel(student: student, joinedChannelIds: joinedChannelIds))
        self.onJoined = onJoined
    }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: "Add Course")

            PillSwitch(options: AddCourseViewModel.Mode.allCases, selection: $viewModel.mode) { $0.rawValue }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 8)

            switch viewModel.mode {
            case .code:   codeContent
            case .browse: browseContent
            }
        }
        .studyverseBackground()
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: viewModel.mode) {
            if viewModel.mode == .browse { await viewModel.loadCoursesIfNeeded() }
        }
        .onChange(of: viewModel.code) { _, newValue in
            let cleaned = String(ChannelService.normalize(code: newValue).prefix(ChannelService.codeLength))
            if cleaned != newValue { viewModel.code = cleaned }
            viewModel.codeChanged()
        }
        .onChange(of: viewModel.didJoin) { _, joined in
            guard joined else { return }
            viewModel.preview = nil
            if let message = viewModel.joinedMessage { onJoined(message) }
            dismiss()
        }
        .sheet(item: $viewModel.preview) { preview in
            CoursePreviewSheet(viewModel: viewModel, preview: preview)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Join code

    private var codeContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.spacing) {
                Text("Enter the 6-character code your tutor shared.")
                    .font(.body)
                    .foregroundStyle(AppTheme.textSecondary)

                InputField(label: "Course code", placeholder: "e.g. K7M2QX",
                           text: $viewModel.code, error: viewModel.codeError,
                           capitalization: .characters)

                PrimaryButton(title: "Find Course", isLoading: viewModel.isWorking) {
                    Task { await viewModel.lookUpCode() }
                }
                .disabled(viewModel.code.count < ChannelService.codeLength)
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.vertical, AppTheme.spacing)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - Browse

    @ViewBuilder
    private var browseContent: some View {
        VStack(spacing: AppTheme.spacing) {
            InputField(label: "Search", placeholder: "Course name, code or tutor",
                       text: $viewModel.searchText, capitalization: .never)
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.top, 8)

            if viewModel.isLoadingCourses {
                Spacer()
                ProgressView().tint(AppTheme.primary)
                Spacer()
            } else if let error = viewModel.browseError {
                Spacer()
                EmptyStateCard(systemImage: "exclamationmark.triangle", title: "Couldn't load courses",
                               message: error) {
                    PrimaryButton(title: "Try Again") { Task { await viewModel.loadCourses() } }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                Spacer()
            } else if viewModel.filteredCourses.isEmpty {
                Spacer()
                EmptyStateCard(systemImage: "magnifyingglass",
                               title: viewModel.courses.isEmpty ? "No courses yet" : "No matches",
                               message: viewModel.courses.isEmpty
                                   ? "Tutors haven't created any courses yet."
                                   : "Try a different name, code or tutor.") {
                    EmptyView()
                }
                .padding(.horizontal, AppTheme.screenPadding)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(viewModel.filteredCourses) { course in
                            Button {
                                Task { await viewModel.openPreview(for: course) }
                            } label: {
                                browseRow(course)
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isWorking)
                        }
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.bottom, 110)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
    }

    private func browseRow(_ course: CourseModel) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "book")
                .font(.title3)
                .foregroundStyle(AppTheme.primary)
                .frame(width: 44, height: 44)
                .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(course.title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                Text("Tutor: \(course.tutorName)")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows the course before you join")
    }
}

#Preview {
    NavigationStack {
        AddCourseView(student: .preview, joinedChannelIds: [])
    }
}
