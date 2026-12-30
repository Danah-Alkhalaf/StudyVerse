//
//  JoinChannelView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  "New channel" screen from the prototype: the student types the join code
//  and taps Join. The code is looked up and joined in one step.
//  Error -> red field + message. Success -> green "Joined successfully".
//

import SwiftUI

struct JoinChannelView: View {
    @Bindable var viewModel: StudentChannelViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool
    @State private var showsSuccess = false

    private var hasError: Bool { viewModel.codeError != nil }

    private var borderColor: Color {
        if hasError { return AppTheme.error }
        if showsSuccess { return AppTheme.success }
        return AppTheme.inputBorder
    }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: "New channel")

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        TextField("Enter join code", text: $viewModel.code)
                            .font(.body)
                            .foregroundStyle(AppTheme.textPrimary)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .focused($isFocused)
                            .submitLabel(.join)
                            .onSubmit { join() }
                            .padding(.horizontal, 14)
                            .frame(height: AppTheme.inputHeight)
                            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: AppTheme.inputRadius, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: AppTheme.inputRadius, style: .continuous)
                                    .strokeBorder(borderColor, lineWidth: 1.2)
                            }
                            .accessibilityLabel("Join code")

                        Button(action: join) {
                            Group {
                                if viewModel.isWorking {
                                    ProgressView().tint(.white)
                                } else {
                                    Text("Join").font(.subheadline.weight(.bold))
                                }
                            }
                            .foregroundStyle(.white)
                            .frame(width: 72, height: AppTheme.inputHeight)
                            .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: AppTheme.inputRadius, style: .continuous))
                        }
                        .disabled(viewModel.code.count < ChannelService.codeLength || viewModel.isWorking || showsSuccess)
                        .opacity(viewModel.code.count < ChannelService.codeLength ? 0.55 : 1)
                    }

                    if let message = viewModel.codeError {
                        Label(message, systemImage: "exclamationmark.circle")
                            .font(.caption)
                            .foregroundStyle(AppTheme.error)
                    } else if showsSuccess {
                        Label("Joined successfully", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(AppTheme.success)
                    } else {
                        Text("Ask your tutor for the 6-character code of their channel.")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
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
            guard joined else { return }
            showsSuccess = true
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                dismiss()
            }
        }
    }

    private func join() {
        guard viewModel.code.count == ChannelService.codeLength, !viewModel.isWorking else { return }
        isFocused = false
        Task {
            await viewModel.lookUp()
            if viewModel.preview != nil { await viewModel.confirmJoin() }
        }
    }
}
