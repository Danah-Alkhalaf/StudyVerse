//
//  LessonMaterialViewModel.swift
//  StudyVerse
//
//  One lesson material inside a channel, from the tutor's side:
//    1 Upload   pick a PDF, read its text on the phone (the PDF isn't stored)
//    2 Generate notes, summary, flashcards and a quiz with Gemini (AIService)
//    3 Assign   share parts with the channel and schedule the quiz
//
//  The material itself is read live from ChannelDetailViewModel.materials,
//  so every save shows up on every screen straight away.
//

import Foundation
import Observation

@MainActor
@Observable
final class LessonMaterialViewModel {
    let channelVM: ChannelDetailViewModel

    private(set) var materialId: String?
    private(set) var jobs: [ContentKind: GenerationStatus] = [:]
    var isUploading = false
    var isSaving = false
    var banner: FeedbackMessage?

    /// Number of flashcards / quiz questions to ask Gemini for.
    var flashcardCount = 15
    var quizQuestionCount = 10
    var quizLevel: AIService.QuizLevel = .mixed

    @ObservationIgnored private var sourceText: String?
    @ObservationIgnored private var pendingTitle = ""

    init(channelVM: ChannelDetailViewModel, material: MaterialModel? = nil) {
        self.channelVM = channelVM
        self.materialId = material?.id
    }

    // MARK: - Reading

    var material: MaterialModel? { channelVM.material(id: materialId) }
    var quiz: QuizModel? { channelVM.quiz(for: material) }
    var channel: ChannelModel { channelVM.channel }
    var tutor: UserModel { channelVM.user }

    var hasUploaded: Bool { materialId != nil }
    var isGenerating: Bool { jobs.values.contains(.generating) }

    func status(of kind: ContentKind) -> GenerationStatus {
        if let job = jobs[kind], job != .ready { return job }
        if material?.has(kind) == true { return .ready }
        return jobs[kind] ?? .notStarted
    }

    /// The first generation error, shown under the tiles.
    var firstError: String? {
        for kind in ContentKind.allCases {
            if case .failed(let message) = status(of: kind) { return message }
        }
        return nil
    }

    var readyCount: Int { ContentKind.allCases.filter { status(of: $0) == .ready }.count }

    /// 1 Upload, 2 Generate, 3 Assign
    var currentStep: Int {
        guard hasUploaded else { return 1 }
        guard let material else { return 2 }
        let assigned = !(material.sharing?.isEmpty ?? true) || material.quizId != nil
        return assigned ? 3 : 2
    }

    private var studentIds: [String] {
        channelVM.members.isEmpty ? channel.memberIds : channelVM.members.compactMap(\.id)
    }

    // MARK: - 1 Upload

    /// Reads the PDF, saves the material (hidden from students) and starts generating.
    @discardableResult
    func uploadAndGenerate(title: String, fileURL: URL) async -> Bool {
        guard channelVM.isTutor, !isUploading else { return false }
        isUploading = true

        var picked: PickedPDF?
        defer { PDFTextExtractor.removeCopy(picked) }

        do {
            let file = try await PDFTextExtractor.inspect(fileURL)
            picked = file
            guard !file.isTooLarge, let localURL = file.localURL else { throw ChannelError.fileTooLarge }

            let text = try await PDFTextExtractor.extractText(from: localURL)
            let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalTitle = cleanTitle.isEmpty ? file.title : cleanTitle

            let material = MaterialModel(
                title: finalTitle,
                fileName: file.fileName,
                fileURL: "",
                extractedText: text,
                kind: .pdf,
                sizeBytes: file.sizeBytes,
                cloudinaryPublicId: "",
                cloudinaryResourceType: "",
                uploadedBy: tutor.id ?? "",
                uploadedByName: tutor.fullName,
                pageCount: file.pageCount,
                sharing: MaterialSharing())          // nothing shared until the tutor assigns it

            materialId = try await ChannelService.shared.addMaterialReturningId(material, to: channelVM.channelId)
            sourceText = text
            pendingTitle = finalTitle
            isUploading = false
        } catch {
            isUploading = false
            banner = .error("Couldn't read the PDF", error.localizedDescription)
            return false
        }

        await generateAll()
        return true
    }

    // MARK: - 1b Reuse a material from another channel of this course

    /// Materials from the tutor's other channels in this course (filled by `loadReusable`).
    private(set) var reusable: [ReusableMaterial] = []
    private(set) var isLoadingReusable = false

    func loadReusable() async {
        guard channelVM.isTutor, !hasUploaded, !isLoadingReusable else { return }
        isLoadingReusable = true
        defer { isLoadingReusable = false }
        do {
            reusable = try await ChannelService.shared.courseMaterials(
                courseId: channel.courseId, tutorId: tutor.id ?? channel.tutorId,
                excluding: channelVM.channelId)
        } catch {
            reusable = []   // the tutor can still upload a new PDF
        }
    }

    /// Copies a material (its PDF text and everything generated) into this channel.
    /// Like an upload, it stays hidden from students until the tutor assigns it here,
    /// and its quiz is scheduled separately for this channel. Missing parts are generated.
    @discardableResult
    func reuse(_ item: ReusableMaterial) async -> Bool {
        guard channelVM.isTutor, !isUploading else { return false }
        isUploading = true

        let source = item.material
        var copy = MaterialModel(
            title: source.title,
            fileName: source.fileName,
            fileURL: "",
            extractedText: source.extractedText,
            kind: source.kind,
            sizeBytes: source.sizeBytes,
            cloudinaryPublicId: "",
            cloudinaryResourceType: "",
            uploadedBy: tutor.id ?? "",
            uploadedByName: tutor.fullName,
            pageCount: source.pageCount,
            sharing: MaterialSharing())              // nothing shared until assigned here
        copy.notes = source.notes
        copy.summary = source.summary
        copy.flashcards = source.flashcards
        copy.quizQuestions = source.quizQuestions

        do {
            materialId = try await ChannelService.shared.addMaterialReturningId(copy, to: channelVM.channelId)
            sourceText = source.extractedText
            pendingTitle = source.title
            isUploading = false
        } catch {
            isUploading = false
            banner = .error("Couldn't copy the material", error.localizedDescription)
            return false
        }

        let missing = ContentKind.allCases.filter { !source.has($0) }
        if missing.isEmpty {
            banner = .success("Material added", "Review it, then assign it to \(channel.name).")
        } else {
            await withTaskGroup(of: Void.self) { group in
                for kind in missing { group.addTask { await self.generate(kind) } }
            }
            banner = .success("Material added", "Missing parts were generated. Review it, then assign it to \(channel.name).")
        }
        return true
    }

    /// Clears this screen so the tutor can upload another PDF.
    /// The material just made stays saved in the channel.
    func startNewMaterial() {
        materialId = nil
        jobs = [:]
        sourceText = nil
        pendingTitle = ""
        banner = nil
    }

    // MARK: - 2 Generate

    /// Generates every part that isn't ready yet, all at the same time.
    func generateAll() async {
        let kinds = ContentKind.allCases.filter { status(of: $0) != .ready && status(of: $0) != .generating }
        await withTaskGroup(of: Void.self) { group in
            for kind in kinds {
                group.addTask { await self.generate(kind) }
            }
        }
        let failed = ContentKind.allCases.filter { kind in
            if case .failed = status(of: kind) { return true }
            return false
        }
        if failed.isEmpty {
            banner = .success("Material ready", "Review it, then assign it to \(channel.name).")
        } else if failed.count < kinds.count {
            banner = .error("Some parts failed", "Tap Retry on \(failed.map(\.title).joined(separator: ", ")).")
        }
    }

    /// Generates (or regenerates) one part and saves it on the material.
    func generate(_ kind: ContentKind) async {
        guard let materialId else { return }
        guard let text = sourceText ?? material?.extractedText, !text.isEmpty else {
            jobs[kind] = .failed("This material has no extracted text.")
            return
        }
        let title = material?.title ?? pendingTitle
        let fileName = material?.fileName
        jobs[kind] = .generating

        do {
            let ai = AIService.shared
            var patch = MaterialPatch()
            // Same as students' courses: all parts at once, each retried when
            // Gemini is busy or slow (low thinking + lighter model set in AIService).
            switch kind {
            case .notes:
                patch.notes = try await AIService.withRetry { try await ai.generateNotes(from: text, title: title) }
            case .summary:
                patch.summary = try await AIService.withRetry { try await ai.generateSummary(from: text, title: title) }
            case .flashcards:
                let count = flashcardCount
                patch.flashcards = try await AIService.withRetry {
                    try await ai.generateFlashcards(from: text, title: title, count: count)
                }
            case .quiz:
                let count = quizQuestionCount
                let level = quizLevel
                patch.quizQuestions = try await AIService.withRetry {
                    try await ai.generateQuiz(from: text, title: title, questionCount: count,
                                              sourceName: fileName, level: level)
                }
            }
            try await ChannelService.shared.update(materialId: materialId, in: channelVM.channelId, with: patch)
            // A new quiz also updates the assigned quiz, as long as it hasn't opened yet.
            if kind == .quiz, let quiz, quiz.status() == .scheduled, let questions = patch.quizQuestions {
                try await ChannelService.shared.updateQuestions(questions, ofQuiz: quiz.id.uuidString, in: channelVM.channelId)
            }
            jobs[kind] = .ready
        } catch {
            jobs[kind] = .failed(error.localizedDescription)
            if case .missingAPIKey? = error as? AIServiceError {
                banner = .error("Gemini isn't set up", error.localizedDescription)
            }
        }
    }

    // MARK: - Edit

    /// Saves the tutor's edits. If the quiz is assigned but hasn't opened yet,
    /// its questions are updated too. Returns what was saved (empty items removed),
    /// or nil if saving failed.
    @discardableResult
    func saveEdits(notes: [NoteSection], summary: [SummarySection],
                   flashcards: [Flashcard], questions: [QuestionModel]) async -> MaterialPatch? {
        guard let materialId, !isSaving else { return nil }
        isSaving = true
        defer { isSaving = false }

        let patch = MaterialPatch(notes: notes.cleanedNotes,
                                  summary: summary.filter { !$0.text.trimmed.isEmpty },
                                  flashcards: flashcards.filter { !$0.question.trimmed.isEmpty && !$0.answer.trimmed.isEmpty },
                                  quizQuestions: questions.filter(\.isComplete))
        do {
            try await ChannelService.shared.update(materialId: materialId, in: channelVM.channelId, with: patch)
            if let quiz, quiz.status() == .scheduled, let updated = patch.quizQuestions, !updated.isEmpty {
                try await ChannelService.shared.updateQuestions(updated, ofQuiz: quiz.id.uuidString, in: channelVM.channelId)
            }
            banner = .success("Changes saved")
            return patch
        } catch {
            banner = .error("Couldn't save your changes", error.localizedDescription)
            return nil
        }
    }

    // MARK: - 3 Assign material

    @discardableResult
    func share(_ sharing: MaterialSharing, visibleFrom: Date, notifyStudents: Bool) async -> Bool {
        guard let materialId, let material, !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }

        do {
            try await ChannelService.shared.update(
                materialId: materialId, in: channelVM.channelId,
                with: MaterialPatch(sharing: sharing, visibleFrom: visibleFrom))

            // Visible later: students can't open it yet, so they aren't told about it yet either.
            let opensLater = visibleFrom > Date().addingTimeInterval(60)
            var message = sharing.isEmpty ? "Students can't see it now."
                : opensLater ? "Students in \(channel.name) can open it from \(visibleFrom.formatted(date: .abbreviated, time: .shortened))."
                : "Students in \(channel.name) can open it."
            if notifyStudents, !sharing.isEmpty, opensLater {
                message += " Students weren't notified because it isn't open yet."
            } else if notifyStudents, !sharing.isEmpty {
                let parts = [sharing.notes ? "notes" : nil, sharing.summary ? "summary" : nil,
                             sharing.flashcards ? "flashcards" : nil, sharing.originalText ? "PDF text" : nil]
                    .compactMap { $0 }.joined(separator: ", ")
                let note = AppNotification(kind: .taskReminder,
                                           title: "New material in \(channel.name)",
                                           body: "\(tutor.fullName) shared \(material.title) (\(parts)).",
                                           channelId: channelVM.channelId)
                do {
                    try await ChannelService.shared.notify(studentIds: studentIds, notification: note)
                } catch {
                    message += " Students couldn't be notified."
                }
            }
            banner = .success(sharing.isEmpty ? "Material hidden" : "Material assigned", message)
            return true
        } catch {
            banner = .error("Couldn't assign the material", error.localizedDescription)
            return false
        }
    }

    // MARK: - 3 Assign quiz

    @discardableResult
    func assignQuiz(title: String, instructions: String, start: Date, end: Date,
                    secondsPerQuestion: Int, hintCost: Int, notifyStudents: Bool) async -> Bool {
        guard let materialId, let material, !isSaving else { return false }
        let questions = material.quizQuestions ?? []
        guard !questions.isEmpty else {
            banner = .error("No quiz yet", "Generate the quiz first.")
            return false
        }
        guard end > start else {
            banner = .error("Check the dates", "The quiz must end after it starts.")
            return false
        }
        isSaving = true
        defer { isSaving = false }

        let cleanTitle = title.trimmed.isEmpty ? "\(material.title) Quiz" : title.trimmed
        // Re-assigning keeps the same id, so students' results stay linked to it.
        let quiz = QuizModel(id: self.quiz?.id ?? UUID(),
                             title: cleanTitle,
                             instructions: instructions.trimmed,
                             materialName: material.fileName,
                             questions: questions,
                             secondsPerQuestion: secondsPerQuestion,
                             hintCost: hintCost,
                             createdBy: tutor.id ?? "",
                             createdAt: self.quiz?.createdAt ?? Date(),
                             channelID: channelVM.channelId,
                             startDate: start,
                             endDate: end)
        do {
            try await ChannelService.shared.assign(quiz, fromMaterial: materialId, to: channelVM.channelId)
            if notifyStudents, self.quiz != nil {
                // Re-assigned: remove the old reminder so students don't get two.
                await ChannelService.shared.removeQuizReminders(quizId: quiz.id.uuidString, studentIds: studentIds)
            }

            // "Start now" saves the current time as the start.
            let opensNow = start <= Date().addingTimeInterval(60)
            let whenText = opensNow
                ? "is open now until \(end.formatted(date: .abbreviated, time: .shortened))"
                : "opens \(start.formatted(date: .abbreviated, time: .shortened))"
            var message = opensNow
                ? "Open now until \(end.formatted(date: .abbreviated, time: .shortened))."
                : "Opens \(start.formatted(date: .abbreviated, time: .shortened))."
            if notifyStudents {
                let reminder = QuizReminder(quizId: quiz.id.uuidString,
                                            title: quiz.title,
                                            tutorName: tutor.fullName,
                                            dueDate: end,
                                            questionCount: quiz.questionCount,
                                            minutes: max(1, Int((Double(quiz.totalTimeInSeconds) / 60).rounded(.up))),
                                            message: quiz.instructions)
                let note = AppNotification(kind: .quizReminder,
                                           title: "New quiz from \(tutor.fullName)",
                                           body: "\(quiz.title) in \(channel.name) \(whenText).",
                                           quiz: reminder,
                                           channelId: channelVM.channelId)
                do {
                    try await ChannelService.shared.notify(studentIds: studentIds, notification: note)
                } catch {
                    message += " Students couldn't be notified."
                }
            }
            banner = .success("Quiz assigned to \(channel.name)", message)
            return true
        } catch {
            banner = .error("Couldn't assign the quiz", error.localizedDescription)
            return false
        }
    }

    func unassignQuiz() async {
        guard let materialId, let quiz else { return }
        do {
            try await ChannelService.shared.unassignQuiz(quiz.id.uuidString, fromMaterial: materialId, in: channelVM.channelId)
            banner = .success("Quiz removed from the channel")
        } catch {
            banner = .error("Couldn't remove the quiz", error.localizedDescription)
        }
    }
}

// MARK: - Small helpers

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

extension QuestionModel {
    /// Has a question, 2+ filled options and a valid correct answer.
    var isComplete: Bool {
        !text.trimmed.isEmpty
            && options.filter { !$0.trimmed.isEmpty }.count >= 2
            && options.indices.contains(correctAnswerIndex)
            && !options[correctAnswerIndex].trimmed.isEmpty
    }
}

private extension Array where Element == NoteSection {
    /// Drops empty bullet points and empty sections.
    var cleanedNotes: [NoteSection] {
        compactMap { section in
            var copy = section
            copy.points = section.points.filter { !$0.trimmed.isEmpty }
            return copy.heading.trimmed.isEmpty && copy.points.isEmpty ? nil : copy
        }
    }
}
