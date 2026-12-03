//
//  QuizModel.swift
//  QuizTest
//
//  Created by Noori on 22/11/2026.
//

import Foundation

/// A quiz made from a PDF. Tutors can assign it to a channel with a start and end date;
/// students can also play it in a group quiz.
struct QuizModel: Identifiable, Codable, Hashable {

    enum Status: String, Codable {
        case draft      // created, not assigned to a channel yet
        case scheduled  // assigned, but hasn't started
        case open       // students can take it now
        case closed     // past the end date
    }

    let id: UUID
    var title: String
    var instructions: String
    var materialName: String           // the PDF it was made from, e.g. "Chapter 3.pdf"
    var questions: [QuestionModel]
    var secondsPerQuestion: Int
    var hintCost: Int                  // coins per hint
    var createdBy: String              // user ID of the tutor/student who made it
    var createdAt: Date

    // Channel assignment (nil until a tutor assigns it)
    var channelID: String?
    var startDate: Date?
    var endDate: Date?

    init(
        id: UUID = UUID(),
        title: String,
        instructions: String = "",
        materialName: String,
        questions: [QuestionModel] = [],
        secondsPerQuestion: Int = 30,
        hintCost: Int = 5,
        createdBy: String,
        createdAt: Date = Date(),
        channelID: String? = nil,
        startDate: Date? = nil,
        endDate: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.instructions = instructions
        self.materialName = materialName
        self.questions = questions
        self.secondsPerQuestion = secondsPerQuestion
        self.hintCost = hintCost
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.channelID = channelID
        self.startDate = startDate
        self.endDate = endDate
    }

    var questionCount: Int { questions.count }

    var isAssigned: Bool { channelID != nil }

    /// Total time if the student uses the full timer on every question.
    var totalTimeInSeconds: Int { questionCount * secondsPerQuestion }

    func status(at date: Date = Date()) -> Status {
        guard isAssigned, let start = startDate, let end = endDate else { return .draft }
        if date < start { return .scheduled }
        if date > end { return .closed }
        return .open
    }

    var isOpen: Bool { status() == .open }

    /// Number of correct answers. `answers` maps a question's ID to the chosen option index.
    func score(for answers: [UUID: Int]) -> Int {
        questions.filter { question in
            guard let chosen = answers[question.id] else { return false }
            return question.isCorrect(chosen)
        }.count
    }

    /// Score as a percentage (0–100).
    func percentage(for answers: [UUID: Int]) -> Int {
        guard questionCount > 0 else { return 0 }
        return Int((Double(score(for: answers)) / Double(questionCount) * 100).rounded())
    }
}

// MARK: - Sample data for SwiftUI previews
extension QuizModel {
    static let sample = QuizModel(
        title: "Chapter 3 Quiz",
        instructions: "Answer each question before the timer runs out. You can use hints, but each one costs coins. Your score is saved when the quiz ends and sent to your tutor.",
        materialName: "Chapter 3.pdf",
        questions: QuestionModel.samples,
        createdBy: "tutor-layla",
        channelID: "biology-channel",
        startDate: Date().addingTimeInterval(-60 * 60),          // started 1 hour ago
        endDate: Date().addingTimeInterval(3 * 24 * 60 * 60)     // ends in 3 days
    )

    static let draftSample = QuizModel(
        title: "Chapter 4 Quiz",
        materialName: "Chapter 4.pdf",
        questions: QuestionModel.samples,
        createdBy: "tutor-layla"
    )
}
