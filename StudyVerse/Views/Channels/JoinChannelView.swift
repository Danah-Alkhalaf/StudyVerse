//
//  JoinChannelView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Student enters a 6-character join code, sees which channel it is,
//  then confirms to join.
//

import SwiftUI

struct JoinChannelView: View {
    @Bindable var viewModel: StudentChannelViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: "Join Channel")

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    Text("Ask your tutor for the 6-character code of their channel.")
                        .font(.body)
                        .foregroundStyle(AppTheme.textSecondary)

                    InputField(label: "Join code", placeholder: "e.g. K7M2QX",
                               text: $viewModel.code, error: viewModel.codeError,
                               capitalization: .characters)

                    if let preview = viewModel.preview {
                        previewCard(preview)
                        PrimaryButton(title: "Join Channel", isLoading: viewModel.isWorking) {
                            Task { await viewModel.confirmJoin() }
                        }
                    } else {
                        PrimaryButton(title: "Find Channel", isLoading: viewModel.isWorking) {
                            Task { await viewModel.lookUp() }
                        }
                        .disabled(viewModel.code.count < ChannelService.codeLength)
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
        .onAppear { viewModel.resetJoin() }
        .onChange(of: viewModel.code) { _, newValue in
            let cleaned = String(ChannelService.normalize(code: newValue).prefix(ChannelService.codeLength))
            if cleaned != newValue { viewModel.code = cleaned }
            viewModel.codeChanged()
        }
        .onChange(of: viewModel.didJoin) { _, joined in
            if joined { dismiss() }
        }
    }

    private func previewCard(_ record: JoinCodeRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Channel found")
                .font(.footnote.bold())
                .foregroundStyle(AppTheme.success)
            Text(record.channelName)
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)
            Text(record.courseName)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
            Text("Tutor: \(record.tutorName)")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
