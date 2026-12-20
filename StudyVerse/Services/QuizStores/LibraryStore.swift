//
//  LibraryStore.swift
//  StudyVerse
//
//  Created by Noori on 22/11/2026.
//

import Foundation
import Combine
import CryptoKit

/// Your quiz library: every quiz made from an uploaded PDF.
///
/// In the app it's filled from the student's lessons (Courses tab): every lesson
/// whose PDF produced a quiz becomes a quiz you can play in a group.
/// Call `sync(with:courses:createdBy:)` whenever the lessons change.
@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var quizzes: [QuizModel]

    init(quizzes: [QuizModel] = []) {
        self.quizzes = quizzes
    }

    var isEmpty: Bool { quizzes.isEmpty }

    /// Newest quizzes show at the top.
    func add(_ quiz: QuizModel) {
        quizzes.insert(quiz, at: 0)
    }

    /// Rebuilds the library from the student's lessons, newest first.
    /// Lessons without a generated quiz are skipped.
    func sync(with lessons: [LessonModel], courses: [StudyCourse], createdBy: String) {
        var courseNames: [String: String] = [:]
        for course in courses {
            if let id = course.id { courseNames[id] = course.name }
        }

        quizzes = lessons
            .sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
            .compactMap { lesson in
                QuizModel(lesson: lesson, courseName: courseNames[lesson.courseId], createdBy: createdBy)
            }
    }
}

// MARK: - A lesson's practice quiz → a QuizModel
extension QuizModel {
    /// Turns a lesson's generated quiz into a quiz for Group Quiz.
    /// Returns nil if the lesson has no quiz yet.
    /// The IDs come from the lesson's ID, so the same lesson always gives the same quiz
    /// (a group keeps pointing at the right quiz when the lessons reload).
    init?(lesson: LessonModel, courseName: String?, createdBy: String) {
        guard let lessonID = lesson.id,
              let practice = lesson.quiz,
              !practice.questions.isEmpty else { return nil }

        let questions = practice.questions.map { question in
            var text = question.prompt
            if let code = question.code, !code.isEmpty {
                text += "\n\n\(code)"
            }
            return QuestionModel(
                id: UUID.stable(from: "lesson/\(lessonID)/question/\(question.id)"),
                text: text,
                options: question.options,
                correctAnswerIndex: question.correctIndex,
                hint: question.hints.first?.text,
                sourceMaterial: lesson.fileName
            )
        }

        // Spread the lesson quiz's total time over its questions (15–60 seconds each).
        let secondsEach = (practice.minutes * 60) / max(1, questions.count)

        let material: String
        if let courseName, !courseName.isEmpty {
            material = "\(courseName) · \(lesson.fileName)"
        } else {
            material = lesson.fileName
        }

        self.init(
            id: UUID.stable(from: "lesson/\(lessonID)"),
            title: lesson.title,
            materialName: material,
            questions: questions,
            secondsPerQuestion: min(60, max(15, secondsEach)),
            createdBy: createdBy,
            createdAt: lesson.createdAt ?? Date()
        )
    }
}

extension UUID {
    /// The same text always gives the same UUID.
    static func stable(from text: String) -> UUID {
        let bytes = Array(SHA256.hash(data: Data(text.utf8)))
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }
}

// MARK: - Sample library (for previews)
extension QuizModel {
    static let librarySamples: [QuizModel] = [
        QuizModel(title: "SQL Joins", materialName: "Chapter 4.pdf",
                  questions: QuestionModel.samples, createdBy: "me"),
        QuizModel(title: "Cell Structure", materialName: "Chapter 3.pdf",
                  questions: QuestionModel.samples, createdBy: "me"),
        QuizModel(title: "Normal Forms", materialName: "Chapter 5.pdf",
                  questions: QuestionModel.samples, createdBy: "me")
    ]
}
