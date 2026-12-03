//
//  QuestionModel.swift
//  QuizTest
//
//  Created by Noori on 22/11/2026.
//

import Foundation

/// One multiple-choice question inside a quiz.
struct QuestionModel: Identifiable, Codable, Hashable {
    let id: UUID
    var text: String
    var options: [String]          // usually 4 answers (A–D)
    var correctAnswerIndex: Int    // 0 = A, 1 = B, 2 = C, 3 = D
    var hint: String?              // shown when the student spends coins on a hint
    var sourceMaterial: String?    // e.g. "Chapter 4.pdf" or "Chapter 3 · Cells"

    init(
        id: UUID = UUID(),
        text: String,
        options: [String],
        correctAnswerIndex: Int,
        hint: String? = nil,
        sourceMaterial: String? = nil
    ) {
        self.id = id
        self.text = text
        self.options = options
        self.correctAnswerIndex = correctAnswerIndex
        self.hint = hint
        self.sourceMaterial = sourceMaterial
    }

    /// Letters shown next to each option.
    static let optionLetters = ["A", "B", "C", "D", "E", "F"]

    /// The text of the correct answer (empty if the index is invalid).
    var correctAnswer: String {
        options.indices.contains(correctAnswerIndex) ? options[correctAnswerIndex] : ""
    }

    var hasHint: Bool {
        guard let hint else { return false }
        return !hint.isEmpty
    }

    func isCorrect(_ selectedIndex: Int) -> Bool {
        selectedIndex == correctAnswerIndex
    }

    func letter(for index: Int) -> String {
        QuestionModel.optionLetters.indices.contains(index) ? QuestionModel.optionLetters[index] : "?"
    }
}

// MARK: - Sample data for SwiftUI previews
extension QuestionModel {
    static let sample = QuestionModel(
        text: "Which organelle makes most of the cell's ATP?",
        options: ["Mitochondria", "Nucleus", "Ribosome", "Cell membrane"],
        correctAnswerIndex: 0,
        hint: "It is often called the powerhouse of the cell.",
        sourceMaterial: "Chapter 3 · Cells"
    )

    static let samples: [QuestionModel] = [
        sample,
        QuestionModel(
            text: "What does the cell membrane control?",
            options: ["Cell shape", "What enters and leaves", "Protein making", "Cell division"],
            correctAnswerIndex: 1,
            hint: "Think of it as the gatekeeper.",
            sourceMaterial: "Chapter 3 · Cells"
        ),
        QuestionModel(
            text: "Where is DNA stored in a plant cell?",
            options: ["Chloroplast", "Nucleus", "Vacuole", "Cell wall"],
            correctAnswerIndex: 1,
            hint: "It's the cell's control center.",
            sourceMaterial: "Chapter 3 · Cells"
        )
    ]
}
