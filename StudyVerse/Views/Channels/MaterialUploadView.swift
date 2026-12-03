//
//  MaterialUploadView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Tutor picks a file (PDF, image, slides, notes), gives it a title, and it
//  is uploaded to Cloudinary. The link is saved in Firestore so students see it.
//

import SwiftUI
import UniformTypeIdentifiers

struct MaterialUploadView: View {
    @Bindable var viewModel: ChannelDetailViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var pickedURL: URL?
    @State private var showsPicker = false
    @State private var showsErrors = false

    private var allowedTypes: [UTType] {
        [.pdf, .image, .plainText, .rtf, .presentation, .spreadsheet,
         UTType(filenameExtension: "docx"), UTType(filenameExtension: "doc"),
         UTType(filenameExtension: "pptx")].compactMap { $0 }
    }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: "Upload Material")

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    InputField(label: "Title", placeholder: "e.g. Week 3 – Linked Lists",
                               text: $title, capitalization: .sentences)

                    fileCard

                    if showsErrors && pickedURL == nil {
                        Label("Choose a file to upload.", systemImage: "exclamationmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.error)
                    }

                    Text("PDF, images, slides, documents · up to 10 MB")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)

                    PrimaryButton(title: "Upload", isLoading: viewModel.isUploading) {
                        showsErrors = true
                        guard let pickedURL else { return }
                        Task {
                            if await viewModel.upload(title: title, fileURL: pickedURL) { dismiss() }
                        }
                    }
                    .padding(.top, 8)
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
        .fileImporter(isPresented: $showsPicker, allowedContentTypes: allowedTypes) { result in
            switch result {
            case .success(let url):
                pickedURL = url
                if title.trimmingCharacters(in: .whitespaces).isEmpty {
                    title = url.deletingPathExtension().lastPathComponent
                }
            case .failure(let error):
                viewModel.banner = .error("Couldn't open that file", error.localizedDescription)
            }
        }
    }

    private var fileCard: some View {
        Button {
            showsPicker = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: pickedURL == nil ? "arrow.up.doc" : MaterialKind(fileName: pickedURL?.lastPathComponent ?? "").icon)
                    .font(.title2)
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 52, height: 52)
                    .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(pickedURL?.lastPathComponent ?? "Choose a file")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(pickedURL == nil ? "Tap to browse your files" : "Tap to choose a different file")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                    .strokeBorder(AppTheme.primary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            }
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isUploading)
    }
}
