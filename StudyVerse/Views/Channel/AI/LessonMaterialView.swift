//
//  LessonMaterialView.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 11/12/2026.
//


//
//  LessonMaterialView.swift
//  StudyVerse
//
//  Tutor: one lesson material in a channel, in three steps.
//    1 Upload    choose a PDF (its text is read on the phone, the file isn't stored)
//    2 Generate  Gemini makes notes, a summary, flashcards and a quiz
//    3 Assign    share the material and schedule the quiz for the channel
//
//  Opened from ChannelDashboardView: "+" for a new material, or by tapping
//  an existing AI material. For a new material, if the tutor's other channels in
//  the same course already have materials, "From this course" lets them reuse one
//  (PDF text and generated content are copied) instead of uploading it again.
//

import SwiftUI
import UniformTypeIdentifiers

struct LessonMaterialView: View {
    @State private var viewModel: LessonMaterialViewModel

    @State private var title = ""
    @State private var pickedURL: URL?
    @State private var showsPicker = false
    @State private var showsErrors = false
    @State private var showsText = false
    @State private var route: Route?
    /// New material: upload a PDF, or reuse one from another channel of the course.
    @State private var source: Source = .upload

    enum Source: Hashable {
        case upload, course
        var title: String { self == .upload ? "Upload new" : "From this course" }
    }

    enum Route: Hashable {
        case generated(ContentKind)
        case assignMaterial
        case assignQuiz
    }

    init(channelVM: ChannelDetailViewModel, material: MaterialModel? = nil) {
        _viewModel = State(initialValue: LessonMaterialViewModel(channelVM: channelVM, material: material))
    }

    private var material: MaterialModel? { viewModel.material }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: material?.title ?? "New Lesson Material")

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    MaterialStepPills(current: viewModel.currentStep)

                    if viewModel.hasUploaded {
                        fileSummary
                        generatedSection
                        assignSection

                        SecondaryButton(title: "Upload Another PDF", isOutline: true) {
                            title = ""
                            pickedURL = nil
                            showsErrors = false
                            source = .upload
                            viewModel.startNewMaterial()
                            Task { await viewModel.loadReusable() }
                        }
                        .disabled(viewModel.isGenerating)
                        .padding(.top, 8)
                    } else {
                        if !viewModel.reusable.isEmpty {
                            PillSwitch(options: [Source.upload, .course], selection: $source) { $0.title }
                        }
                        if source == .course, !viewModel.reusable.isEmpty {
                            reuseList
                        } else {
                            uploadForm
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, 8)
                .padding(.bottom, 90)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.loadReusable() }
        .fileImporter(isPresented: $showsPicker, allowedContentTypes: [.pdf]) { result in
            switch result {
            case .success(let url):
                pickedURL = url
                if title.trimmed.isEmpty { title = url.deletingPathExtension().lastPathComponent }
            case .failure(let error):
                viewModel.banner = .error("Couldn't open that file", error.localizedDescription)
            }
        }
        .sheet(isPresented: $showsText) {
            if let material { ExtractedPDFMaterialView(material: material) }
        }
        .navigationDestination(item: $route) { route in
            switch route {
            case .generated(let kind): GeneratedMaterialView(viewModel: viewModel, startTab: kind)
            case .assignMaterial:      AssignMaterialView(viewModel: viewModel)
            case .assignQuiz:          AssignQuizView(viewModel: viewModel)
            }
        }
    }

    // MARK: - Step 1b: reuse a material from this course

    private var reuseList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Materials from your other \(viewModel.channel.courseName) channels. The copy stays hidden from students here until you assign it, and its quiz is scheduled separately.")
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)

            VStack(spacing: 0) {
                ForEach(Array(viewModel.reusable.enumerated()), id: \.element.id) { index, item in
                    reuseRow(item)
                    if index < viewModel.reusable.count - 1 {
                        Divider()
                            .overlay(AppTheme.textSecondary.opacity(0.15))
                            .padding(.leading, 68)
                    }
                }
            }
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .disabled(viewModel.isUploading)

            if viewModel.isUploading {
                HStack(spacing: 8) {
                    ProgressView().tint(AppTheme.primary)
                    Text("Adding the material…")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
    }

    private func reuseRow(_ item: ReusableMaterial) -> some View {
        let parts = item.readyParts
        let detail = parts.isEmpty
            ? "From \(item.channelName) · PDF text only"
            : "From \(item.channelName) · \(parts.map(\.title).joined(separator: ", "))"

        return Button {
            Task { await viewModel.reuse(item) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "doc.richtext.fill")
                    .font(.title3)
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 40, height: 40)
                    .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.material.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(AppTheme.primary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(ChannelRowButtonStyle())
        .accessibilityLabel("\(item.material.title), \(detail)")
        .accessibilityHint("Adds this material to \(viewModel.channel.name)")
    }

    // MARK: - Step 1: upload

    private var uploadForm: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing) {
            InputField(label: "Title", placeholder: "e.g. Ch 4: SQL Joins",
                       text: $title, capitalization: .sentences)

            filePicker

            if showsErrors && pickedURL == nil {
                Label("Choose a PDF first.", systemImage: "exclamationmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.error)
            }

            VStack(spacing: 4) {
                Stepper("Flashcards: \(viewModel.flashcardCount)", value: $viewModel.flashcardCount, in: 5...30, step: 5)
                Stepper("Quiz questions: \(viewModel.quizQuestionCount)", value: $viewModel.quizQuestionCount, in: 5...20)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppTheme.textPrimary)
            .padding(14)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            Text("PDF only · up to 25 MB · the file itself is not stored. Students see nothing until you assign it.")
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)

            if !GeminiConfig.isConfigured {
                Label("Gemini isn't set up yet: add GEMINI_API_KEY to Secrets.plist.", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.error)
            }

            PrimaryButton(title: "Upload & Generate", isLoading: viewModel.isUploading) {
                showsErrors = true
                guard let pickedURL else { return }
                Task { await viewModel.uploadAndGenerate(title: title, fileURL: pickedURL) }
            }
            .padding(.top, 4)
        }
    }

    private var filePicker: some View {
        Button { showsPicker = true } label: {
            HStack(spacing: 12) {
                Image(systemName: pickedURL == nil ? "arrow.up.doc" : "doc.richtext.fill")
                    .font(.title2)
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 52, height: 52)
                    .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(pickedURL?.lastPathComponent ?? "Choose a PDF")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(pickedURL == nil ? "Choose a PDF from your files" : "Tap to choose a different PDF")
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

    // MARK: - File summary

    private var fileSummary: some View {
        HStack(spacing: 12) {
            Text("PDF")
                .font(.caption2.weight(.bold))
                .foregroundStyle(AppTheme.primary)
                .frame(width: 44, height: 44)
                .background(AppTheme.surface.opacity(0.8), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(material?.fileName ?? "Reading PDF…")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text(fileDetail)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)

            if material?.hasText == true {
                Button("View text") { showsText = true }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.primary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background(AppTheme.surface.opacity(0.8), in: Capsule())
            }
        }
        .padding(14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var fileDetail: String {
        guard let material else { return "" }
        var parts: [String] = []
        if let pages = material.pageCount { parts.append("\(pages) page\(pages == 1 ? "" : "s")") }
        if let date = material.createdAt { parts.append("uploaded " + date.formatted(.dateTime.month(.abbreviated).day())) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Step 2: generated content

    private var generatedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(text: "Generated Content")
                if viewModel.isGenerating {
                    ProgressView().tint(AppTheme.primary)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(ContentKind.allCases) { kind in
                    GenerationTile(kind: kind,
                                   status: viewModel.status(of: kind),
                                   detail: material.map { $0.countText(of: kind) } ?? "",
                                   onOpen: { route = .generated(kind) },
                                   onRetry: { Task { await viewModel.generate(kind) } })
                }
            }

            if let message = viewModel.firstError {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.error)
            }
        }
    }

    // MARK: - Step 3: assign

    private var assignSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "Assign to \(viewModel.channel.name)")

            assignRow(title: "Study material",
                      detail: sharedDetail,
                      isAssigned: !(material?.sharing?.isEmpty ?? true),
                      isEnabled: material != nil) { route = .assignMaterial }

            assignRow(title: "Quiz",
                      detail: viewModel.quiz?.scheduleText() ?? (material?.has(.quiz) == true ? "Not assigned" : "Generate the quiz first"),
                      isAssigned: viewModel.quiz != nil,
                      isEnabled: material?.has(.quiz) == true) { route = .assignQuiz }
        }
    }

    private var sharedDetail: String {
        guard let material, let sharing = material.sharing, !sharing.isEmpty else { return "Not assigned" }
        let chips = material.sharedChips.filter { $0 != "Quiz" }
        if let from = material.visibleFrom, from > Date() {
            return chips.joined(separator: ", ") + " · from " + from.formatted(date: .abbreviated, time: .shortened)
        }
        return chips.joined(separator: ", ")
    }

    private func assignRow(title: String, detail: String, isAssigned: Bool,
                           isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                // Green check = already assigned to this channel.
                Image(systemName: isAssigned ? "checkmark.circle.fill" : "circle.dashed")
                    .font(.title3)
                    .foregroundStyle(isAssigned ? AppTheme.success : AppTheme.textSecondary.opacity(0.6))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(isAssigned ? "Assigned · \(detail)" : detail)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(2)
                }
                Spacer()
                if isAssigned {
                    Text("Edit")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.primary)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 32)
                        .background(AppTheme.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(AppTheme.primary.opacity(0.35), lineWidth: 1))
                } else {
                    Text("Assign")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 32)
                        .background(AppTheme.primary.opacity(isEnabled ? 1 : 0.4), in: Capsule())
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isAssigned ? "Assigned" : "Not assigned")
        .accessibilityHint(isAssigned ? "Edits the assignment" : "Assigns it to the channel")
    }
}
