//
//  StudyCourseService.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Every Firestore read and write for the student's own courses and lessons.
//  Paths are listed in StudyCourseModels.swift.
//

import Foundation
import FirebaseFirestore

/// Only the material fields of a lesson (progress and details stay as they are).
private struct LessonContentPatch: Encodable {
    var notes: [NoteSection]
    var summary: [SummarySection]
    var flashcards: [Flashcard]
    var quiz: PracticeQuiz?
    var isSampleContent: Bool
}

@MainActor
final class StudyCourseService {
    static let shared = StudyCourseService()
    private let db = Firestore.firestore()
    private init() {}

    private func courses(_ uid: String) -> CollectionReference {
        db.collection("users").document(uid).collection("courses")
    }

    private func lessons(_ uid: String) -> CollectionReference {
        db.collection("users").document(uid).collection("lessons")
    }

    // MARK: - Real-time lists

    func listenToCourses(uid: String,
                         onChange: @escaping ([StudyCourse]) -> Void,
                         onError: @escaping (Error) -> Void) -> ListenerRegistration {
        courses(uid).addSnapshotListener { snapshot, error in
            if let error { onError(error); return }
            let items = snapshot?.documents.compactMap { try? $0.data(as: StudyCourse.self, with: .estimate) } ?? []
            onChange(items)
        }
    }

    func listenToLessons(uid: String,
                         onChange: @escaping ([LessonModel]) -> Void,
                         onError: @escaping (Error) -> Void) -> ListenerRegistration {
        lessons(uid).addSnapshotListener { snapshot, error in
            if let error { onError(error); return }
            let items = snapshot?.documents.compactMap { document -> LessonModel? in
                do {
                    return try document.data(as: LessonModel.self, with: .estimate)
                } catch {
                    print("❌ Couldn't read lesson \(document.documentID):", error)
                    return nil
                }
            } ?? []
            onChange(items)
        }
    }

    // MARK: - One-time reads

    /// Every lesson that has a quiz, newest first, with its course name
    /// (for "Share a quiz" in chat).
    func fetchQuizzes(uid: String) async throws -> [SharedQuiz] {
        let courseDocuments = try await courses(uid).getDocuments().documents
        let courseNames = Dictionary(uniqueKeysWithValues: courseDocuments.map {
            ($0.documentID, $0.data()["name"] as? String ?? "")
        })
        return try await lessons(uid).getDocuments().documents
            .compactMap { try? $0.data(as: LessonModel.self) }
            .sorted { ($0.createdAt ?? .now) > ($1.createdAt ?? .now) }
            .compactMap { lesson in
                guard let quiz = lesson.quiz, !quiz.questions.isEmpty else { return nil }
                return SharedQuiz(title: lesson.title,
                                  courseName: courseNames[lesson.courseId] ?? "",
                                  quiz: quiz)
            }
    }

    // MARK: - Writes

    /// Creates a course and returns its id.
    func addCourse(name: String, description: String, uid: String) async throws -> String {
        let course = StudyCourse(name: name, description: description)
        let ref = courses(uid).document()
        let batch = db.batch()
        try batch.setData(from: course, forDocument: ref)
        try await batch.commit()
        return ref.documentID
    }

    /// Saves a lesson and the PDF's text in one batch. Returns the lesson id.
    func addLesson(_ lesson: LessonModel, sourceText: String, uid: String) async throws -> String {
        let ref = lessons(uid).document()
        let batch = db.batch()
        try batch.setData(from: lesson, forDocument: ref)
        batch.setData(["text": sourceText, "createdAt": FieldValue.serverTimestamp()],
                      forDocument: ref.collection("source").document("text"))
        try await batch.commit()
        return ref.documentID
    }

    /// The PDF text saved with a lesson (used to create more material later).
    func sourceText(lessonId: String, uid: String) async throws -> String {
        let document = try await lessons(uid).document(lessonId).collection("source").document("text").getDocument()
        return document.data()?["text"] as? String ?? ""
    }

    /// Saves a lesson's generated material (after "Create more").
    func updateContent(of lesson: LessonModel, uid: String) async throws {
        guard let id = lesson.id else { return }
        let patch = LessonContentPatch(notes: lesson.notes, summary: lesson.summary,
                                       flashcards: lesson.flashcards, quiz: lesson.quiz,
                                       isSampleContent: lesson.isSampleContent)
        try await lessons(uid).document(id).updateData(try Firestore.Encoder().encode(patch))
    }

    func updateProgress(_ progress: LessonProgress, lessonId: String, uid: String) async throws {
        let encoded = try Firestore.Encoder().encode(progress)
        try await lessons(uid).document(lessonId).updateData(["progress": encoded])
    }
}
