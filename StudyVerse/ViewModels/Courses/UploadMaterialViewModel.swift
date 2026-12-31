//
//  UploadMaterialViewModel.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Upload Material: pick a PDF, choose what to create, generate.
//  The first Gemini request also checks for inappropriate content; if it fails, nothing is saved.
//  The PDF is read on the phone and then deleted; only its text and the
//  generated material are saved.
//

import Foundation
import Observation

@MainActor
@Observable
final class UploadMaterialViewModel {
    let courseId: String
    /// From the Lesson field on Add course. When empty, the file name is used.
    let lessonTitle: String?

    var picked: PickedPDF?
    var fileError: String?
    var isReadingFile = false

    var selectedKinds: Set<ContentKind> = Set(ContentKind.allCases)
    var isGenerating = false
    var generationFailed = false
    var generationError: String?        // e.g. "You're offline…", "Gemini is busy…"
    var stepText: String?               // "Creating notes… (1 of 4)"
    /// Parts that couldn't be made in the last run (the lesson keeps the rest).
    var lastFailures: [ContentKind: String] = [:]

    init(courseId: String, lessonTitle: String?) {
        self.courseId = courseId
        self.lessonTitle = lessonTitle
    }

    var canGenerate: Bool {
        guard let picked else { return false }
        return !picked.isTooLarge && fileError == nil && !selectedKinds.isEmpty && !isGenerating
    }

    // MARK: - File

    func pick(_ result: Result<URL, Error>) async {
        generationFailed = false
        switch result {
        case .failure(let error):
            fileError = error.localizedDescription
        case .success(let url):
            isReadingFile = true
            defer { isReadingFile = false }
            do {
                let file = try await PDFTextExtractor.inspect(url)
                PDFTextExtractor.removeCopy(picked)
                picked = file
                fileError = file.isTooLarge ? "File is too large. Choose a PDF under 25 MB." : nil
            } catch {
                PDFTextExtractor.removeCopy(picked)
                picked = nil
                fileError = error.localizedDescription
            }
        }
    }

    func removeFile() {
        PDFTextExtractor.removeCopy(picked)
        picked = nil
        fileError = nil
        generationFailed = false
    }

    func toggle(_ kind: ContentKind) {
        if selectedKinds.contains(kind) { selectedKinds.remove(kind) } else { selectedKinds.insert(kind) }
    }

    // MARK: - Generate

    /// Reads the PDF, makes the material and saves the lesson. Returns the lesson id.
    func generate(using store: CoursesStore) async -> String? {
        guard canGenerate, let picked, let url = picked.localURL else { return nil }
        isGenerating = true
        generationFailed = false
        generationError = nil
        lastFailures = [:]
        stepText = nil
        defer { isGenerating = false; stepText = nil }

        do {
            let text = try await PDFTextExtractor.extractText(from: url)
            let title = (lessonTitle?.isEmpty == false) ? lessonTitle! : picked.title
            let total = selectedKinds.count
            var finished = 0
            stepText = "Creating your material… (0 of \(total) ready)"
            let content = try await ContentGeneration.current.generate(from: text, title: title, kinds: selectedKinds) { [weak self] _ in
                finished += 1
                self?.stepText = "Creating your material… (\(min(finished, total)) of \(total) ready)"
            }
            lastFailures = content.failures

            let lesson = LessonModel(courseId: courseId,
                                     title: title,
                                     fileName: picked.fileName,
                                     pageCount: picked.pageCount,
                                     sizeBytes: picked.sizeBytes,
                                     notes: content.notes,
                                     summary: content.summary,
                                     flashcards: content.flashcards,
                                     quiz: content.quiz,
                                     progress: LessonProgress(),
                                     isSampleContent: content.isSample)
            let id = try await store.addLesson(lesson, sourceText: text)
            PDFTextExtractor.removeCopy(picked)         // the PDF is never kept
            self.picked = nil
            return id
        } catch let error as PDFTextExtractor.Failure {
            fileError = error.localizedDescription
            return nil
        } catch let error as StudyMaterialError {
            fileError = error.localizedDescription      // stays until another PDF is picked
            return nil
        } catch let error as AIServiceError {
            generationFailed = true
            generationError = error.errorDescription
            return nil
        } catch {
            generationFailed = true
            return nil
        }
    }
}
