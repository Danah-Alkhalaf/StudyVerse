//
//  MaterialSharing.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 11/12/2026.
//


//
//  MaterialSharing.swift
//  StudyVerse
//
//  What a tutor shares from one channel material, plus small helpers the
//  channel screens use to read a material's AI content.
//
//  Firestore (fields on channels/{channelId}/materials/{materialId}):
//    notes, summary, flashcards, quizQuestions, quizId, sharing, visibleFrom
//  Assigned quizzes live in channels/{channelId}/quizzes/{quizId} (QuizModel).
//

import Foundation

/// Which parts of a material students can open.
struct MaterialSharing: Codable, Equatable {
    var originalText = false     // the text read from the PDF
    var notes = false
    var summary = false
    var flashcards = false

    var isEmpty: Bool { !originalText && !notes && !summary && !flashcards }
}

/// Fields written with `merge: true`. A nil field is left out of the write,
/// so each save only touches what it sets.
struct MaterialPatch: Encodable {
    var pageCount: Int? = nil
    var notes: [NoteSection]? = nil
    var summary: [SummarySection]? = nil
    var flashcards: [Flashcard]? = nil
    var quizQuestions: [QuestionModel]? = nil
    var quizId: String? = nil
    var sharing: MaterialSharing? = nil
    var visibleFrom: Date? = nil
}

/// Where one generation job is.
enum GenerationStatus: Equatable {
    case notStarted
    case generating
    case ready
    case failed(String)

    var label: String {
        switch self {
        case .notStarted: return "Not generated"
        case .generating: return "Generating…"
        case .ready:      return "Ready"
        case .failed:     return "Failed"
        }
    }
}

extension ContentKind {
    /// Short title for the tab bar ("Cards" instead of "Flashcards").
    var tabTitle: String { self == .flashcards ? "Cards" : title }

    var icon: String {
        switch self {
        case .notes:      return "doc.text"
        case .summary:    return "text.alignleft"
        case .flashcards: return "rectangle.on.rectangle"
        case .quiz:       return "questionmark.circle"
        }
    }
}

extension MaterialModel {
    func has(_ kind: ContentKind) -> Bool {
        switch kind {
        case .notes:      return !(notes ?? []).isEmpty
        case .summary:    return !(summary ?? []).isEmpty
        case .flashcards: return !(flashcards ?? []).isEmpty
        case .quiz:       return !(quizQuestions ?? []).isEmpty
        }
    }

    func count(of kind: ContentKind) -> Int {
        switch kind {
        case .notes:      return notes?.count ?? 0
        case .summary:    return summary?.count ?? 0
        case .flashcards: return flashcards?.count ?? 0
        case .quiz:       return quizQuestions?.count ?? 0
        }
    }

    /// "8 notes", "24 cards", "10 questions"
    func countText(of kind: ContentKind) -> String {
        let n = count(of: kind)
        switch kind {
        case .notes:      return "\(n) note\(n == 1 ? "" : "s")"
        case .summary:    return "summary"
        case .flashcards: return "\(n) card\(n == 1 ? "" : "s")"
        case .quiz:       return "\(n) question\(n == 1 ? "" : "s")"
        }
    }

    var isAIMaterial: Bool { sharing != nil }

    var hasText: Bool { !(extractedText ?? "").isEmpty }

    /// Shared with students (quiz sharing is decided by the assigned QuizModel).
    func isShared(_ kind: ContentKind) -> Bool {
        guard let sharing else { return false }
        switch kind {
        case .notes:      return sharing.notes && has(.notes)
        case .summary:    return sharing.summary && has(.summary)
        case .flashcards: return sharing.flashcards && has(.flashcards)
        case .quiz:       return quizId != nil
        }
    }

    var isTextShared: Bool { sharing == nil ? hasText : (sharing?.originalText ?? false) }

    /// Whether a student should see this material in the channel right now.
    func isVisibleToStudents(at date: Date = Date()) -> Bool {
        guard let sharing else { return true }                    // older material
        let anything = !sharing.isEmpty || quizId != nil
        return anything && (visibleFrom ?? .distantPast) <= date
    }

    /// Chips for the material row: what students get.
    var sharedChips: [String] {
        guard isAIMaterial else { return [kind.label] }
        var chips: [String] = []
        if isTextShared { chips.append("PDF") }
        if isShared(.summary) { chips.append("Summary") }
        if isShared(.notes) { chips.append("Notes") }
        if isShared(.flashcards) { chips.append("Cards") }
        if quizId != nil { chips.append("Quiz") }
        return chips
    }
}