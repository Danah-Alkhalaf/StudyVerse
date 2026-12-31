//
//  StudyContentGenerator.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Turns a PDF's text into notes, a summary, flashcards and a quiz.
//
//  - GeminiContentGenerator: the real one. Uses Dana's AIService (Gemini) to
//    write notes, a summary, flashcards and a practice quiz.
//  - PlaceholderContentGenerator: used only when there is no Gemini key on
//    this Mac (Secrets.plist), so teammates without a key can still test.
//    It builds simple material from the PDF's own sentences, and lessons
//    made with it show a "Sample material" note.
//

import Foundation

struct GeneratedContent {
    var notes: [NoteSection] = []
    var summary: [SummarySection] = []
    var flashcards: [Flashcard] = []
    var quiz: PracticeQuiz?
    var isSample = false
    /// Parts that couldn't be made, with the reason (e.g. Gemini was busy).
    var failures: [ContentKind: String] = [:]

    var isEmpty: Bool {
        notes.isEmpty && summary.isEmpty && flashcards.isEmpty && (quiz?.questions.isEmpty ?? true)
    }
}

protocol StudyContentGenerator {
    /// `onStep` is called as each part finishes (for "Creating material… 1 of 4 ready").
    func generate(from text: String, title: String, kinds: Set<ContentKind>,
                  onStep: @escaping (ContentKind) -> Void) async throws -> GeneratedContent
}

enum ContentGeneration {
    /// Gemini when a key is set up, otherwise the sample generator.
    static var current: StudyContentGenerator {
        GeminiConfig.apiKey == nil ? PlaceholderContentGenerator() : GeminiContentGenerator()
    }

    static var usesAI: Bool { GeminiConfig.apiKey != nil }
}

/// Thrown when Gemini finds the PDF unsuitable, so no lesson is created.
enum StudyMaterialError: LocalizedError {
    case inappropriate
    var errorDescription: String? {
        "This PDF can't be used because it has inappropriate content. Choose a different study PDF."
    }
}

// MARK: - Gemini (Dana's AIService)

struct GeminiContentGenerator: StudyContentGenerator {
    var questionCount = 10
    var flashcardCount = 15

    /// Makes the chosen parts AT THE SAME TIME (like the tutor's channel material),
    /// each retried when Gemini is busy or slow (AIService.withRetry). Gemini uses
    /// low thinking and the lighter model for summary and flashcards, so a lesson
    /// takes about as long as its slowest part. Parts that still fail are listed in
    /// `failures`; it only throws when nothing could be made at all.
    ///
    /// Every part also checks that the PDF is appropriate, so a lesson is never made
    /// from an unchecked PDF, even if some parts fail. `onStep` is called as each
    /// part finishes.
    func generate(from text: String, title: String, kinds: Set<ContentKind>,
                  onStep: @escaping (ContentKind) -> Void) async throws -> GeneratedContent {
        let ai = AIService.shared
        let questionCount = questionCount
        let flashcardCount = flashcardCount

        enum Part {
            case notes([NoteSection]), summary([SummarySection]), flashcards([Flashcard]), quiz(PracticeQuiz)
        }

        var content = GeneratedContent(isSample: false)
        var firstError: Error?

        try await withThrowingTaskGroup(of: (ContentKind, Result<Part, Error>).self) { group in
            for kind in ContentKind.allCases where kinds.contains(kind) {
                group.addTask {
                    do {
                        let part: Part
                        switch kind {
                        case .notes:
                            part = .notes(try await AIService.withRetry {
                                try await ai.generateNotes(from: text, title: title, checkContent: true)
                            })
                        case .summary:
                            part = .summary(try await AIService.withRetry {
                                try await ai.generateSummary(from: text, title: title, checkContent: true)
                            })
                        case .flashcards:
                            part = .flashcards(try await AIService.withRetry {
                                try await ai.generateFlashcards(from: text, title: title, count: flashcardCount, checkContent: true)
                            })
                        case .quiz:
                            let questions = try await AIService.withRetry {
                                try await ai.generateQuiz(from: text, title: title, questionCount: questionCount, checkContent: true)
                            }
                            guard let quiz = Self.practiceQuiz(from: questions) else { throw AIServiceError.invalidResponse }
                            part = .quiz(quiz)
                        }
                        return (kind, .success(part))
                    } catch {
                        return (kind, .failure(error))
                    }
                }
            }

            for try await (kind, result) in group {
                switch result {
                case .success(.notes(let notes)):           content.notes = notes
                case .success(.summary(let summary)):       content.summary = summary
                case .success(.flashcards(let cards)):      content.flashcards = cards
                case .success(.quiz(let quiz)):             content.quiz = quiz
                case .failure(let error as StudyMaterialError):
                    group.cancelAll()
                    throw error                         // inappropriate: stop, create nothing
                case .failure(let error):
                    print("❌ Couldn't generate \(kind.title):", error.localizedDescription)
                    firstError = firstError ?? error
                    content.failures[kind] = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                }
                onStep(kind)
            }
        }

        if content.isEmpty {
            throw firstError ?? ContentGenerationError.notEnoughText
        }
        return content
    }

    /// Turns Gemini's questions (quiz team's QuestionModel) into the lesson's
    /// practice quiz. Each question gets two hints: Gemini's hint, then a
    /// second clue; each one crosses out a wrong option.
    static func practiceQuiz(from questions: [QuestionModel]) -> PracticeQuiz? {
        let items = questions.compactMap { question -> PracticeQuestion? in
            guard question.options.count >= 2,
                  question.options.indices.contains(question.correctAnswerIndex) else { return nil }
            let wrong = question.options.indices
                .filter { $0 != question.correctAnswerIndex }
                .shuffled()
            var hints: [QuizHint] = []
            if let first = wrong.first {
                hints.append(QuizHint(text: question.hasHint ? question.hint! : "I crossed out one wrong answer.",
                                      rulesOutIndex: first))
            }
            if wrong.count > 2 {
                hints.append(QuizHint(text: "Here's another one: I crossed out a second wrong answer.",
                                      rulesOutIndex: wrong[1]))
            }
            return PracticeQuestion(prompt: question.text,
                                    code: nil,
                                    options: question.options,
                                    correctIndex: question.correctAnswerIndex,
                                    difficulty: .unrated,
                                    hints: hints)
        }
        guard !items.isEmpty else { return nil }
        return PracticeQuiz(minutes: max(2, Int((Double(items.count) * 0.8).rounded(.up))),
                            xpReward: 100,
                            questions: items)
    }
}

enum ContentGenerationError: LocalizedError {
    case notEnoughText
    var errorDescription: String? {
        "Something went wrong while reading your PDF. Please try again."
    }
}

// MARK: - Placeholder (until the AI is added)

struct PlaceholderContentGenerator: StudyContentGenerator {

    func generate(from text: String, title: String, kinds: Set<ContentKind>,
                  onStep: @escaping (ContentKind) -> Void) async throws -> GeneratedContent {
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
