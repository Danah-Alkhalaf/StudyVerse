//
//  SharedQuiz.swift
//  StudyVerse
//
//  Owner: Malak
//
//  A practice quiz from Courses sent in a chat (messages/{id}.sharedQuiz).
//  The message holds its own copy of the questions, because other people
//  can't read your lessons. The copy stays the same if you later change or
//  remake the quiz in Courses.
//

import Foundation

struct SharedQuiz: Codable, Equatable {
    var title: String           // the lesson's title
    var courseName: String
    var quiz: PracticeQuiz

    static let icon = "📝"

    /// Shown in the chat list ("📝 Quiz: Chapter 3").
    var previewText: String { "\(Self.icon) Quiz: \(title)" }

    /// "10 questions · 10 min"
    var detailText: String {
        let count = quiz.questions.count
        return "\(count) question\(count == 1 ? "" : "s") · \(quiz.minutes) min"
    }
}

/// The shared quiz being opened from a message.
struct OpenedQuiz: Identifiable, Hashable {
    let id: String              // message id
    let quiz: SharedQuiz

    static func == (lhs: OpenedQuiz, rhs: OpenedQuiz) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension MessageModel {
    /// What Group Info → Search looks through: the text, a PDF's name, a quiz's title.
    var searchableText: String {
        var parts: [String] = []
        if !text.isEmpty { parts.append(text) }
        if let attachment, attachment.kind == .document { parts.append(attachment.fileName) }
        if let sharedQuiz { parts.append(sharedQuiz.title) }
        return parts.joined(separator: " · ")
    }
}
