//
//  StudyCourseModels.swift
//  StudyVerse
//
//  Owner: Malak
//
//  A student's own courses and lessons. A lesson is one uploaded PDF and
//  the study material made from it (notes, summary, flashcards, quiz).
//  The PDF itself is never stored: only the text read from it and the
//  generated material.
//
//  Firestore layout
//    users/{uid}/courses/{courseId}              -> StudyCourse
//    users/{uid}/lessons/{lessonId}              -> LessonModel
//    users/{uid}/lessons/{lessonId}/source/text  -> { text } (the PDF's text,
//                                                   kept so more material can be
//                                                   generated later)
//

import Foundation
import FirebaseFirestore

// MARK: - Course

struct StudyCourse: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var name: String
    var description: String
    @ServerTimestamp var createdAt: Date?
}

// MARK: - What can be generated

enum ContentKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case notes, summary, flashcards, quiz

    var id: String { rawValue }

    var title: String {
        switch self {
        case .notes:      return "Notes"
        case .summary:    return "Summary"
        case .flashcards: return "Flashcards"
        case .quiz:       return "Quiz"
        }
    }
}

// MARK: - Lesson

struct LessonModel: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var courseId: String
    var title: String
    var fileName: String
    var pageCount: Int
    var sizeBytes: Int
    var notes: [NoteSection]
    var summary: [SummarySection]
    var flashcards: [Flashcard]
    var quiz: PracticeQuiz?
    var progress: LessonProgress
    /// True while the content comes from the placeholder generator (before the AI is added).
    var isSampleContent: Bool
    @ServerTimestamp var createdAt: Date?

    /// The parts that were generated, in tab order.
    var availableKinds: [ContentKind] {
        ContentKind.allCases.filter { has($0) }
    }

    func has(_ kind: ContentKind) -> Bool {
        switch kind {
        case .notes:      return !notes.isEmpty
        case .summary:    return !summary.isEmpty
        case .flashcards: return !flashcards.isEmpty
        case .quiz:       return !(quiz?.questions.isEmpty ?? true)
        }
    }

    /// 0...1. The average of every generated part:
    /// notes/summary count once scrolled to the end, flashcards and quiz
    /// count by how far the student got.
    var completion: Double {
        var parts: [Double] = []
        if has(.notes)      { parts.append(progress.notesDone ? 1 : 0) }
        if has(.summary)    { parts.append(progress.summaryDone ? 1 : 0) }
        if has(.flashcards) { parts.append(min(Double(progress.flashcardsSeen) / Double(flashcards.count), 1)) }
        if let quiz, has(.quiz) {
            parts.append(min(Double(progress.quizAnswered) / Double(quiz.questions.count), 1))
        }
        guard !parts.isEmpty else { return 0 }
        return parts.reduce(0, +) / Double(parts.count)
    }

    var isDone: Bool { completion >= 0.999 }

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: Int64(sizeBytes), countStyle: .file)
    }
}

/// How far the student got in one lesson.
struct LessonProgress: Codable, Equatable {
    var opened = false
    var notesDone = false
    var summaryDone = false
    var flashcardsSeen = 0          // highest card reached in the deck
    var quizAnswered = 0            // most questions answered in one attempt
    var bestScore: Int? = nil       // best quiz score, in percent
    var lastAttempt: PracticeAttempt? = nil   // for "Review last attempt"
}

/// A finished practice quiz, saved so the student can look back at it
/// without retaking it.
struct PracticeAttempt: Codable, Equatable {
    /// Question id -> the option the student picked (unanswered ones are missing).
    var answers: [String: Int]
    var questionIds: [String]           // the quiz this attempt belongs to
    var correctCount: Int
    var questionCount: Int
    var scorePercent: Int
    var hintsUsed: Int
    var xpEarned: Int
    var timedOut: Bool
    var finishedAt: Date

    /// Only reviewable while the lesson still has the same quiz
    /// (after "Create more" makes a new quiz, the old answers no longer fit).
    func matches(_ quiz: PracticeQuiz) -> Bool {
        questionIds == quiz.questions.map(\.id)
    }
}

// MARK: - Generated material

struct NoteSection: Identifiable, Codable, Equatable {
    var id = UUID().uuidString
    var heading: String
    var points: [String]
}

struct SummarySection: Identifiable, Codable, Equatable {
    var id = UUID().uuidString
    var label: String               // e.g. "OVERVIEW", "KEY TAKEAWAYS", "EXAM FOCUS"
    var text: String
}

struct Flashcard: Identifiable, Codable, Equatable {
    var id = UUID().uuidString
    var question: String
    var answer: String
}

struct PracticeQuiz: Codable, Equatable {
    var minutes: Int                // time for the whole quiz
    var xpReward: Int               // XP for a perfect score
    var questions: [PracticeQuestion]

    static let hintCost = 10        // XP taken off the reward for each hint
}

enum QuestionDifficulty: String, Codable {
    case easy, medium, hard
    case unrated            // AI questions: no difficulty chip is shown

    var label: String {
        switch self {
        case .easy:    return "Easy"
        case .medium:  return "Medium"
        case .hard:    return "Hard"
        case .unrated: return ""
        }
    }
}

struct PracticeQuestion: Identifiable, Codable, Equatable {
    var id = UUID().uuidString
    var prompt: String
    var code: String?               // optional code snippet shown under the question
    var options: [String]           // 4 options, A to D
    var correctIndex: Int
    var difficulty: QuestionDifficulty
    var hints: [QuizHint]
}

struct QuizHint: Codable, Equatable {
    var text: String
    var rulesOutIndex: Int?         // a wrong option this hint crosses out
}
