//
//  CoursesStore.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Live copy of the student's courses and lessons, shared by every Courses
//  screen through the SwiftUI environment:
//      @Environment(CoursesStore.self) private var store
//

import Foundation
import Observation
import FirebaseFirestore

@MainActor
@Observable
final class CoursesStore {
    let student: UserModel

    var courses: [StudyCourse] = []
    var lessons: [LessonModel] = []
    var isLoading = true
    var banner: FeedbackMessage?

    @ObservationIgnored private var courseListener: ListenerRegistration?
    @ObservationIgnored private var lessonListener: ListenerRegistration?
    @ObservationIgnored private let service = StudyCourseService.shared

    init(student: UserModel) {
        self.student = student
    }

    var uid: String? { student.id }

    // MARK: - Listening

    func start() {
        guard courseListener == nil, let uid else { isLoading = false; return }
        courseListener = service.listenToCourses(uid: uid) { [weak self] courses in
            self?.courses = courses.sorted { ($0.createdAt ?? .now) > ($1.createdAt ?? .now) }
            self?.isLoading = false
        } onError: { [weak self] error in
            self?.isLoading = false
            self?.banner = .error("Couldn't load your courses", error.localizedDescription)
        }
        lessonListener = service.listenToLessons(uid: uid) { [weak self] lessons in
            self?.lessons = lessons
        } onError: { [weak self] error in
            self?.banner = .error("Couldn't load your lessons", error.localizedDescription)
        }
    }

    func stop() {
        courseListener?.remove(); courseListener = nil
        lessonListener?.remove(); lessonListener = nil
    }

    // MARK: - Reading

    func course(id: String) -> StudyCourse? {
        courses.first { $0.id == id }
    }

    func lesson(id: String) -> LessonModel? {
        lessons.first { $0.id == id }
    }

    /// Newest first.
    func lessons(in courseId: String) -> [LessonModel] {
        lessons.filter { $0.courseId == courseId }
               .sorted { ($0.createdAt ?? .now) > ($1.createdAt ?? .now) }
    }

    /// 0...1: the average of the course's lessons (0 when it has none).
    func completion(ofCourse courseId: String) -> Double {
        let items = lessons(in: courseId)
        guard !items.isEmpty else { return 0 }
        return items.map(\.completion).reduce(0, +) / Double(items.count)
    }

    // MARK: - Writing

    enum StoreError: LocalizedError {
        case notLoggedIn, missingName, duplicateName, missingLessonName
        var errorDescription: String? {
            switch self {
            case .notLoggedIn:   return "Please log in again."
            case .missingName:   return "Enter a course name."
            case .duplicateName: return "You already have a course with this name."
            case .missingLessonName: return "Enter a lesson name."
            }
        }
    }

    /// Adds a course and returns its id.
    func addCourse(name: String, description: String) async throws -> String {
        guard let uid else { throw StoreError.notLoggedIn }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { throw StoreError.missingName }
        guard !courses.contains(where: { $0.name.caseInsensitiveCompare(cleanName) == .orderedSame }) else {
            throw StoreError.duplicateName
        }
        return try await service.addCourse(name: cleanName,
                                           description: description.trimmingCharacters(in: .whitespacesAndNewlines),
                                           uid: uid)
    }

    func renameCourse(id: String, to name: String) async throws {
        guard let uid else { throw StoreError.notLoggedIn }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { throw StoreError.missingName }
        guard !courses.contains(where: { $0.id != id && $0.name.caseInsensitiveCompare(cleanName) == .orderedSame }) else {
            throw StoreError.duplicateName
        }
        try await service.renameCourse(id: id, name: cleanName, uid: uid)
    }

    func renameLesson(id: String, to title: String) async throws {
        guard let uid else { throw StoreError.notLoggedIn }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { throw StoreError.missingLessonName }
        try await service.renameLesson(id: id, title: cleanTitle, uid: uid)
    }

    /// Deletes a lesson; the listener takes it off the screen. The result shows as a banner.
    func deleteLesson(id: String) async {
        guard let uid else { return }
        do {
            try await service.deleteLesson(id: id, uid: uid)
            banner = .success("Lesson deleted")
        } catch {
            banner = .error("Couldn't delete the lesson", "Check your connection and try again.")
        }
    }

    /// Deletes a course and its lessons. The result shows as a banner.
    func deleteCourse(id: String) async {
        guard let uid else { return }
        do {
            try await service.deleteCourse(id: id, uid: uid)
            banner = .success("Course deleted")
        } catch {
            banner = .error("Couldn't delete the course", "Check your connection and try again.")
        }
    }

    /// Saves a new lesson and shows it straight away (before the listener catches up).
    func addLesson(_ lesson: LessonModel, sourceText: String) async throws -> String {
        guard let uid else { throw StoreError.notLoggedIn }
        let id = try await service.addLesson(lesson, sourceText: sourceText, uid: uid)
        if self.lesson(id: id) == nil {
            var saved = lesson
            saved.id = id
            saved.createdAt = .now
            lessons.append(saved)
        }
        return id
    }

    /// Creates more material for an existing lesson from its saved PDF text
    /// (e.g. the quiz, if it couldn't be made the first time).
    func createMore(_ kind: ContentKind, for lessonId: String) async throws {
        guard let uid, var lesson = self.lesson(id: lessonId) else { throw StoreError.notLoggedIn }
        let text = try await service.sourceText(lessonId: lessonId, uid: uid)
        let content = try await ContentGeneration.current.generate(from: text, title: lesson.title,
                                                                    kinds: [kind]) { _ in }
        if let reason = content.failures[kind] { throw CreateMoreError.failed(reason) }

        switch kind {
        case .notes:      lesson.notes = content.notes
        case .summary:    lesson.summary = content.summary
        case .flashcards: lesson.flashcards = content.flashcards
        case .quiz:       lesson.quiz = content.quiz
        }
        if !content.isSample { lesson.isSampleContent = false }

        try await service.updateContent(of: lesson, uid: uid)
        if let index = lessons.firstIndex(where: { $0.id == lessonId }) {
            lessons[index] = lesson
        }
    }

    enum CreateMoreError: LocalizedError {
        case failed(String)
        var errorDescription: String? {
            if case .failed(let reason) = self { return reason }
            return nil
        }
    }

    /// Changes a lesson's progress, updates the screen at once, and saves it.
    /// Only saves when something actually changed.
    func updateProgress(of lessonId: String, _ change: (inout LessonProgress) -> Void) {
        guard let uid, let index = lessons.firstIndex(where: { $0.id == lessonId }) else { return }
        var progress = lessons[index].progress
        change(&progress)
        guard progress != lessons[index].progress else { return }
        lessons[index].progress = progress

        Task { [weak self] in
            do {
                try await StudyCourseService.shared.updateProgress(progress, lessonId: lessonId, uid: uid)
            } catch {
                self?.banner = .error("Couldn't save your progress", error.localizedDescription)
            }
        }
    }
}
