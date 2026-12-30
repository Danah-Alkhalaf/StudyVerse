//
//  CreateChannelView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Tutor form: pick a course (or make a new one), name the channel, and get
//  a join code to share with students.
//

import SwiftUI

struct CreateChannelView: View {
    @Bindable var viewModel: ChannelViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: viewModel.createdChannel == nil ? "Create Channel" : "Channel Created")

            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    if let channel = viewModel.createdChannel {
                        successContent(channel)
                    } else {
                        form
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, AppTheme.spacing)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { viewModel.prepareForm() }
    }

    // MARK: Form

    private var form: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Course")
                    .font(.footnote.bold())
                    .foregroundStyle(AppTheme.textPrimary)

                Picker("Course", selection: $viewModel.selectedCourseTag) {
                    ForEach(viewModel.courses) { course in
                        Text(course.title).tag(course.id ?? "")
                    }
                    Text("＋ New course").tag(ChannelViewModel.newCourseTag)
                }
                .pickerStyle(.menu)
                .tint(AppTheme.primary)
                .frame(maxWidth: .infinity, minHeight: AppTheme.inputHeight, alignment: .leading)
                .padding(.horizontal, 12)
                .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: AppTheme.inputRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: AppTheme.inputRadius, style: .continuous)
                        .strokeBorder(AppTheme.inputBorder, lineWidth: 1.2)
                }
            }

            if viewModel.isNewCourse {
                InputField(label: "Course name", placeholder: "e.g. Data Structures",
                           text: $viewModel.newCourseName, error: viewModel.courseNameError,
                           capitalization: .words)
                InputField(label: "Course code (optional)", placeholder: "e.g. IT8108",
                           text: $viewModel.newCourseCode, capitalization: .characters)
            }

            InputField(label: "Channel name", placeholder: "e.g. Section A – Sunday",
                       text: $viewModel.channelName, error: viewModel.channelNameError,
                       capitalization: .words)
            InputField(label: "Description (optional)", placeholder: "What is this channel for?",
                       text: $viewModel.channelDescription, capitalization: .sentences)

            PrimaryButton(title: "Create Channel", isLoading: viewModel.isCreating) {
                Task { await viewModel.createChannel() }
            }
            .padding(.top, 8)
        }
    }

    // MARK: Success

    private func successContent(_ channel: ChannelModel) -> some View {
        VStack(spacing: AppTheme.spacing) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(AppTheme.success)
                .padding(.top, 16)
                .accessibilityHidden(true)

            Text(channel.name)
                .font(.title2.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
            Text("Share this code with your students so they can join.")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)

            JoinCodeCard(code: channel.joinCode)

            PrimaryButton(title: "Done") {
                viewModel.resetForm()
                dismiss()
            }
            .padding(.top, 8)
        }
    }
}
