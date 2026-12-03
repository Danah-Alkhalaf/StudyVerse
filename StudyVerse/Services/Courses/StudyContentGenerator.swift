//
//  StudyContentGenerator.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Turns a PDF's text into notes, a summary, flashcards and a quiz.
//
//  The AI service will be added later. Until then the app uses
//  PlaceholderContentGenerator, which builds simple material straight from
//  the PDF's sentences (fill-in-the-blank cards and questions), so every
//  screen can be built and tested with real data.
//
//  To switch to the AI later: write an `AIContentGenerator` that conforms to
//  `StudyContentGenerator`, and change `ContentGeneration.current`.
//

import Foundation

struct GeneratedContent {
    var notes: [NoteSection] = []
    var summary: [SummarySection] = []
    var flashcards: [Flashcard] = []
    var quiz: PracticeQuiz?
    var isSample = false

    var isEmpty: Bool {
        notes.isEmpty && summary.isEmpty && flashcards.isEmpty && (quiz?.questions.isEmpty ?? true)
    }
}

protocol StudyContentGenerator {
    func generate(from text: String, title: String, kinds: Set<ContentKind>) async throws -> GeneratedContent
}

enum ContentGeneration {
    /// The generator the app uses. Swap this for the AI one later.
    static let current: StudyContentGenerator = PlaceholderContentGenerator()
}

enum ContentGenerationError: LocalizedError {
    case notEnoughText
    var errorDescription: String? {
        "Something went wrong while reading your PDF. Please try again."
    }
}

// MARK: - Placeholder (until the AI is added)

struct PlaceholderContentGenerator: StudyContentGenerator {

    func generate(from text: String, title: String, kinds: Set<ContentKind>) async throws -> GeneratedContent {
        try? await Task.sleep(for: .milliseconds(700))       // feels like real generation

        let sentences = Self.sentences(in: text)
        let keywords = Self.keywords(in: sentences)
        guard sentences.count >= 3, keywords.count >= 4 else { throw ContentGenerationError.notEnoughText }

        var content = GeneratedContent(isSample: true)
        if kinds.contains(.notes)      { content.notes = Self.notes(sentences, keywords: keywords) }
        if kinds.contains(.summary)    { content.summary = Self.summary(sentences, keywords: keywords) }
        if kinds.contains(.flashcards) { content.flashcards = Self.flashcards(sentences, keywords: keywords) }
        if kinds.contains(.quiz)       { content.quiz = Self.quiz(sentences, keywords: keywords) }

        guard !content.isEmpty else { throw ContentGenerationError.notEnoughText }
        return content
    }

    // MARK: Text helpers

    private static let stopWords: Set<String> = [
        "because", "between", "through", "without", "however", "therefore", "another", "should",
        "would", "could", "which", "these", "those", "their", "there", "where", "while", "other",
        "about", "before", "after", "within", "during", "against", "example", "following", "chapter"
    ]

    /// Sentences of a sensible length, with line breaks and extra spaces removed.
    static func sentences(in text: String) -> [String] {
        let flat = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        var result: [String] = []
        flat.enumerateSubstrings(in: flat.startIndex..., options: .bySentences) { substring, _, _, _ in
            guard let sentence = substring?.trimmingCharacters(in: .whitespaces) else { return }
            if (40...240).contains(sentence.count) { result.append(sentence) }
        }
        return result
    }

    /// The most frequent longer words, most frequent first.
    static func keywords(in sentences: [String]) -> [String] {
        var counts: [String: Int] = [:]
        for sentence in sentences {
            for word in words(in: sentence) {
                let lower = word.lowercased()
                guard lower.count >= 6, !stopWords.contains(lower) else { continue }
                counts[lower, default: 0] += 1
            }
        }
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
                     .map(\.key)
    }

    static func words(in sentence: String) -> [String] {
        sentence.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    }

    /// The sentence with one keyword blanked out, and that word as it appeared.
    static func cloze(_ sentence: String, keywords: [String]) -> (question: String, answer: String)? {
        let present = keywords.prefix(40).filter { sentence.range(of: $0, options: .caseInsensitive) != nil }
        guard let word = present.max(by: { $0.count < $1.count }),
              let range = sentence.range(of: word, options: .caseInsensitive) else { return nil }
        let answer = String(sentence[range])
        return (sentence.replacingCharacters(in: range, with: "_____"), answer)
    }

    // MARK: Builders

    static func notes(_ sentences: [String], keywords: [String]) -> [NoteSection] {
        let groups = stride(from: 0, to: min(sentences.count, 12), by: 3).map {
            Array(sentences[$0..<min($0 + 3, sentences.count)])
        }
        return groups.prefix(4).map { group in
            let heading = keywords.first { key in group.contains { $0.range(of: key, options: .caseInsensitive) != nil } }
            return NoteSection(heading: heading?.capitalized ?? "Key idea", points: group)
        }
    }

    static func summary(_ sentences: [String], keywords: [String]) -> [SummarySection] {
        let middle = sentences.count / 2
        let takeaways = sentences[middle..<min(middle + 2, sentences.count)]
        return [
            SummarySection(label: "OVERVIEW", text: sentences.prefix(2).joined(separator: " ")),
            SummarySection(label: "KEY TAKEAWAYS", text: takeaways.joined(separator: " ")),
            SummarySection(label: "EXAM FOCUS",
                           text: "Know these terms: " + keywords.prefix(4).map(\.capitalized).joined(separator: ", ") + ".")
        ]
    }

    static func flashcards(_ sentences: [String], keywords: [String]) -> [Flashcard] {
        sentences.compactMap { cloze($0, keywords: keywords) }
            .prefix(12)
            .map { Flashcard(question: "Fill the blank: \($0.question)", answer: $0.answer) }
    }

    static func quiz(_ sentences: [String], keywords: [String]) -> PracticeQuiz? {
        var questions: [PracticeQuestion] = []
        let difficulties: [QuestionDifficulty] = [.easy, .medium, .hard]

        for sentence in sentences.reversed() {               // different sentences from the flashcards
            guard questions.count < 10, let item = cloze(sentence, keywords: keywords) else { continue }
            let i = questions.count
            let wrong = keywords.filter { $0.caseInsensitiveCompare(item.answer) != .orderedSame }
            guard wrong.count >= 3 else { continue }
            let start = (i * 3) % max(wrong.count - 2, 1)
            var options = Array(wrong[start..<start + 3])
            let correctIndex = i % 4
            options.insert(item.answer.lowercased(), at: correctIndex)

            let wrongIndexes = (0..<4).filter { $0 != correctIndex }
            let first = item.answer.first.map { String($0).uppercased() } ?? "?"
            questions.append(PracticeQuestion(
                prompt: "Which word completes the sentence?",
                code: item.question,
                options: options,
                correctIndex: correctIndex,
                difficulty: difficulties[i % 3],
                hints: [
                    QuizHint(text: "The missing word starts with “\(first)”.", rulesOutIndex: wrongIndexes[0]),
                    QuizHint(text: "It has \(item.answer.count) letters.", rulesOutIndex: wrongIndexes[1])
                ]))
        }
        guard !questions.isEmpty else { return nil }
        return PracticeQuiz(minutes: max(2, Int((Double(questions.count) * 0.8).rounded(.up))),
                            xpReward: 100,
                            questions: questions)
    }
}
