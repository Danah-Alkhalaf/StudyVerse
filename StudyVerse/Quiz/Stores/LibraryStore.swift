//
//  LibraryStore.swift
//  QuizTest
//
//  Created by Noori on 22/11/2026.
//

import Foundation
import Combine

/// Your quiz library: every quiz made from an uploaded PDF.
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
