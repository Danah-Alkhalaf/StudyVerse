//
//  UploadMaterialView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Pick a study PDF (PDF only, up to 25 MB), choose what to create
//  (Notes, Summary, Flashcards, Quiz) and generate. Shows the design's
//  "File is too large" and "Couldn't generate content" states.
//

import SwiftUI
import UniformTypeIdentifiers

struct UploadMaterialView: View {
    @Environment(CoursesStore.self) private var store
    @Binding var path: NavigationPath
    @State private var viewModel: UploadMaterialViewModel
    @State private var showsPicker = false

    init(courseId: String, lessonTitle: String?, path: Binding<NavigationPath>) {
        _viewModel = State(initialValue: UploadMaterialViewModel(courseId: courseId, lessonTitle: lessonTitle))
        _path = path
    }

    var body: some View {
        VStack(spacing: 0) {
            CourseBackHeader(title: "Upload Material",
                             subtitle: subtitle)

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    dropZone

                    SecondaryButton(title: "Browse File") { showsPicker = true }
                        .disabled(viewModel.isGenerating || viewModel.isReadingFile)

                    if viewModel.isReadingFile {
                        ProgressView("Checking your PDF…")
                            .tint(AppTheme.primary)
                            .frame(maxWidth: .infinity)
                    }

                    if let picked = viewModel.picked {
                        fileCard(picked)
                    }

                    if let error = viewModel.fileError {
                        Label(error, systemImage: "exclamationmark.circle")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(AppTheme.error)
                    }

                    if viewModel.generationFailed {
                        failureCard
                    } else {
                        kindPicker
                    }

                    PrimaryButton(title: viewModel.generationFailed ? "Try again" : "Generate Content",
                                  isLoading: viewModel.isGenerating) {
                        generate()
                    }
                    .disabled(!viewModel.canGenerate)

                    if viewModel.isGenerating {
                        Text(viewModel.stepText ?? (ContentGeneration.usesAI
                             ? "Gemini is reading your PDF. This can take a minute or two."
                             : "Reading your PDF and creating your material…"))
                            .font(.footnote)
                            .foregroundStyle(AppTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, AppTheme.spacing)
            }
        }
        .studyverseBackground()
        .hidesFloatingTabBar()          // keeps Generate Content clear of the navbar
        .fileImporter(isPresented: $showsPicker, allowedContentTypes: [.pdf]) { result in
            Task { await viewModel.pick(result) }
        }
        .onDisappear {
            // Leaving without generating: delete the private copy of the PDF.
            if !viewModel.isGenerating { viewModel.removeFile() }
        }
    }

    private var subtitle: String {
        let course = store.course(id: viewModel.courseId)?.name ?? ""
        if let lesson = viewModel.lessonTitle, !lesson.isEmpty {
            return course.isEmpty ? lesson : "\(course) · \(lesson)"
        }
        return course
    }

    // MARK: - Pieces

    private var dropZone: some View {
        Button { showsPicker = true } label: {
            VStack(spacing: 10) {
                Image(systemName: "square.and.arrow.up")
                    .font(.title2)
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 56, height: 56)
                    .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text("Add a study PDF")
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text("PDF only · up to 25 MB")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 26)
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                    .strokeBorder(AppTheme.primary.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [7, 5]))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isGenerating || viewModel.isReadingFile)
        .accessibilityLabel("Add a study PDF, PDF only, up to 25 megabytes")
    }

    private func fileCard(_ file: PickedPDF) -> some View {
        HStack(spacing: 12) {
            Text("PDF")
                .font(.caption.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .frame(width: 52, height: 52)
                .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(file.fileName)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)
                Text("\(file.pagesText) · \(file.sizeText)")
                    .font(.subheadline)
                    .foregroundStyle(file.isTooLarge ? AppTheme.error : AppTheme.textSecondary)
            }
            Spacer(minLength: 0)

            Button { viewModel.removeFile() } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isGenerating)
            .accessibilityLabel("Remove \(file.fileName)")
        }
        .padding(12)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .overlay {
            if file.isTooLarge {
                RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                    .strokeBorder(AppTheme.error, lineWidth: 1.5)
            }
        }
    }

    private var kindPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What should we create?")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)

            ChipFlowLayout(spacing: 8) {
                ForEach(ContentKind.allCases) { kind in
                    let isOn = viewModel.selectedKinds.contains(kind)
                    // Not chosen: white with a border. Chosen: shaded, thicker border and a tick.
                    Button { viewModel.toggle(kind) } label: {
                        HStack(spacing: 6) {
                            if isOn {
                                Image(systemName: "checkmark")
                                    .font(.caption.bold())
                            }
                            Text(kind.title)
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 40)
                        .background(isOn ? AppTheme.card : AppTheme.surface, in: Capsule())
                        .overlay {
                            Capsule().strokeBorder(isOn ? AppTheme.primary : AppTheme.primary.opacity(0.25),
                                                   lineWidth: isOn ? 1.5 : 1)
                        }
                        .animation(.easeInOut(duration: 0.15), value: isOn)
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isGenerating)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }

            if viewModel.selectedKinds.isEmpty {
                Text("Choose at least one.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.error)
            }
        }
        .padding(.top, 4)
    }

    private var failureCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle")
                .foregroundStyle(AppTheme.error)
            VStack(alignment: .leading, spacing: 2) {
                Text("Couldn't generate content")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppTheme.error)
                Text(viewModel.generationError ?? "Something went wrong while reading your PDF. Please try again.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(AppTheme.error.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(AppTheme.error.opacity(0.6), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Generate

    private func generate() {
        Task {
            guard let id = await viewModel.generate(using: store) else { return }
            let first = store.lesson(id: id)?.availableKinds.first ?? .notes
            if viewModel.lastFailures.isEmpty {
                store.banner = .success("Lesson created", store.lesson(id: id)?.title)
            } else {
                let missing = ContentKind.allCases.filter { viewModel.lastFailures[$0] != nil }.map(\.title)
                store.banner = .error("Lesson created, but \(missing.joined(separator: " and ")) couldn't be made",
                                      "Open the lesson and tap them under “Create more” to try again.")
            }
            // Replace Upload Material with the new lesson.
            path.removeLast()
            path.append(CoursesRoute.lesson(id, first))
        }
    }
}
