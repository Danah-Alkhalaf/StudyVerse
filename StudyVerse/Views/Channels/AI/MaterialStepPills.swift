//
//  MaterialStepPills.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 11/12/2026.
//


//
//  GeneratedContentViews.swift
//  StudyVerse
//
//  Pieces shared by the tutor's and the student's AI material screens:
//  notes / summary / flashcards / quiz views, their editors, the step pills
//  and the status tiles.
//

import SwiftUI

// MARK: - Step pills (1 Upload · 2 Generate · 3 Assign)

struct MaterialStepPills: View {
    let current: Int
    private let steps = ["Upload", "Generate", "Assign"]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(steps.indices, id: \.self) { index in
                let number = index + 1
                let isOn = number <= current
                Text("\(number) \(steps[index])")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isOn ? Color.white : AppTheme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(isOn ? AppTheme.primary : AppTheme.card, in: Capsule())
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current) of 3: \(steps[max(0, min(current - 1, 2))])")
    }
}

// MARK: - Generated content tile (Notes · Ready)

struct GenerationTile: View {
    let kind: ContentKind
    let status: GenerationStatus
    var detail: String = ""
    var onOpen: () -> Void
    var onRetry: () -> Void

    var body: some View {
        Button(action: status == .ready ? onOpen : onRetry) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: kind.icon)
                    .font(.title3)
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 36, height: 36)
                    .background(AppTheme.surface.opacity(0.75), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)

                HStack(alignment: .firstTextBaseline) {
                    Text(kind.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer(minLength: 4)
                    statusView
                }
                if !detail.isEmpty, status == .ready {
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(status == .generating)
        .accessibilityElement(children: .combine)
        .accessibilityHint(status == .ready ? "Opens the \(kind.title.lowercased())" : "Generates the \(kind.title.lowercased())")
    }

    @ViewBuilder
    private var statusView: some View {
        switch status {
        case .generating:
            ProgressView().controlSize(.small).tint(AppTheme.primary)
        case .ready:
            Text("Ready").font(.caption2.weight(.semibold)).foregroundStyle(AppTheme.success)
        case .failed:
            Label("Retry", systemImage: "arrow.clockwise")
                .font(.caption2.weight(.bold))
                .foregroundStyle(AppTheme.error)
        case .notStarted:
            Text("Generate").font(.caption2.weight(.bold)).foregroundStyle(AppTheme.primary)
        }
    }
}

// MARK: - Notes

struct NotesListView: View {
    let notes: [NoteSection]

    var body: some View {
        VStack(spacing: 10) {
            ForEach(notes) { section in
                VStack(alignment: .leading, spacing: 8) {
                    Text(section.heading)
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(Array(section.points.enumerated()), id: \.offset) { _, point in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("•").accessibilityHidden(true)
                            Text(point).fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textPrimary)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }
}

// MARK: - Summary

struct SummaryListView: View {
    let summary: [SummarySection]

    var body: some View {
        VStack(spacing: 10) {
            ForEach(summary) { section in
                VStack(alignment: .leading, spacing: 6) {
                    Text(section.label.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(0.8)
                        .foregroundStyle(AppTheme.textSecondary)
                    Text(section.text)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - Flashcards (swipe to browse, tap to flip)

struct FlashcardDeckView: View {
    let cards: [Flashcard]
    @State private var index = 0
    @State private var flipped: Set<String> = []

    var body: some View {
        VStack(spacing: 10) {
            TabView(selection: $index) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { offset, card in
                    cardView(card)
                        .padding(.horizontal, 2)
                        .tag(offset)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 300)

            HStack(spacing: 5) {
                ForEach(dotRange, id: \.self) { i in
                    Circle()
                        .fill(i == index ? AppTheme.primary : AppTheme.primary.opacity(0.25))
                        .frame(width: 6, height: 6)
                }
            }
            .accessibilityHidden(true)

            Text("Card \(min(index + 1, cards.count)) of \(cards.count)")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .onChange(of: cards.count) { _, count in index = min(index, max(count - 1, 0)) }
    }

    /// Up to 7 dots around the current card.
    private var dotRange: [Int] {
        let start = max(0, min(index - 3, cards.count - 7))
        return Array(start..<min(start + 7, cards.count))
    }

    private func cardView(_ card: Flashcard) -> some View {
        let isFlipped = flipped.contains(card.id)
        return ZStack {
            face(label: "QUESTION", text: card.question, hint: "Tap to see the answer · swipe to browse")
                .opacity(isFlipped ? 0 : 1)
            face(label: "ANSWER", text: card.answer, hint: "Tap to see the question")
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                .opacity(isFlipped ? 1 : 0)
        }
        .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.35)) {
                if isFlipped { flipped.remove(card.id) } else { flipped.insert(card.id) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isFlipped ? "Answer: \(card.answer)" : "Question: \(card.question)")
        .accessibilityHint("Double tap to flip. Swipe left or right for other cards.")
        .accessibilityAddTraits(.isButton)
    }

    private func face(label: String, text: String, hint: String) -> some View {
        VStack(spacing: 12) {
            Text(label)
                .font(.caption2.weight(.bold))
                .tracking(1)
                .foregroundStyle(AppTheme.textSecondary)
            Text(text)
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
            Text(hint)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }
}

// MARK: - Quiz questions (tutor preview, correct answer ticked)

struct QuizQuestionsPreview: View {
    let questions: [QuestionModel]

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Array(questions.enumerated()), id: \.element.id) { number, question in
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(number + 1). \(question.text)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(question.options.indices, id: \.self) { i in
                        let isCorrect = i == question.correctAnswerIndex
                        HStack {
                            Text(question.options[i])
                                .font(.footnote.weight(isCorrect ? .bold : .regular))
                            Spacer()
                            if isCorrect {
                                Image(systemName: "checkmark").font(.footnote.bold())
                            }
                        }
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(isCorrect ? AppTheme.surface.opacity(0.85) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .accessibilityLabel(isCorrect ? "\(question.options[i]), correct answer" : question.options[i])
                    }

                    if let hint = question.hint, !hint.isEmpty {
                        Label(hint, systemImage: "lightbulb")
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }
}

// MARK: - Quiz schedule card (what students see before opening the quiz)

struct QuizScheduleCard: View {
    let quiz: QuizModel
    let channelName: String
    let tutorName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(quiz.title)
                    .font(.title2.bold())
                    .foregroundStyle(AppTheme.textPrimary)
                Text("\(channelName) · \(tutorName)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            HStack(spacing: 10) {
                dateTile("Starts", quiz.startDate)
                dateTile("Ends", quiz.endDate)
            }

            HStack(spacing: 10) {
                fact("\(quiz.questionCount)", "Questions")
                fact("\(quiz.secondsPerQuestion) sec", "Each")
                fact("\(quiz.hintCost)", "Coins / hint")
            }

            if !quiz.instructions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Instructions")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(quiz.instructions)
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private func dateTile(_ label: String, _ date: Date?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundStyle(AppTheme.textSecondary)
            Text(date?.formatted(.dateTime.month(.abbreviated).day()) ?? "–")
                .font(.headline).foregroundStyle(AppTheme.textPrimary)
            Text(date?.formatted(date: .omitted, time: .shortened) ?? "")
                .font(.caption2).foregroundStyle(AppTheme.textSecondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).foregroundStyle(AppTheme.textPrimary)
            Text(label).font(.caption2).foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

extension QuizModel.Status {
    var label: String {
        switch self {
        case .draft:     return "Not assigned"
        case .scheduled: return "Scheduled"
        case .open:      return "Live"
        case .closed:    return "Closed"
        }
    }
}

// MARK: - Editors (tutor)

/// A multi-line text box on a white field.
struct EditorField: View {
    let label: String
    @Binding var text: String
    var minHeight: CGFloat = 44

    var body: some View {
        TextField(label, text: $text, axis: .vertical)
            .font(.subheadline)
            .foregroundStyle(AppTheme.textPrimary)
            .padding(10)
            .frame(minHeight: minHeight, alignment: .topLeading)
            .background(AppTheme.surface.opacity(0.85), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityLabel(label)
    }
}

private struct RemoveButton: View {
    let label: String
    let action: () -> Void
    var body: some View {
        Button(role: .destructive, action: action) {
            Image(systemName: "trash")
                .font(.footnote)
                .foregroundStyle(AppTheme.error)
                .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
        }
        .accessibilityLabel(label)
    }
}

private struct AddRowButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.primary)
                .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                .background(AppTheme.surface.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct NotesEditor: View {
    @Binding var notes: [NoteSection]

    var body: some View {
        VStack(spacing: 10) {
            ForEach($notes) { $section in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        EditorField(label: "Heading", text: $section.heading)
                        RemoveButton(label: "Delete section") { notes.removeAll { $0.id == section.id } }
                    }
                    ForEach(section.points.indices, id: \.self) { i in
                        HStack {
                            EditorField(label: "Point", text: Binding(
                                get: { section.points.indices.contains(i) ? section.points[i] : "" },
                                set: { if section.points.indices.contains(i) { section.points[i] = $0 } }))
                            RemoveButton(label: "Delete point") {
                                if section.points.indices.contains(i) { section.points.remove(at: i) }
                            }
                        }
                    }
                    Button { section.points.append("") } label: {
                        Label("Add point", systemImage: "plus").font(.footnote.weight(.semibold))
                    }
                    .foregroundStyle(AppTheme.primary)
                    .frame(minHeight: AppTheme.minTapSize)
                }
                .padding(14)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            AddRowButton(title: "Add section") { notes.append(NoteSection(heading: "", points: [""])) }
        }
    }
}

struct SummaryEditor: View {
    @Binding var summary: [SummarySection]

    var body: some View {
        VStack(spacing: 10) {
            ForEach($summary) { $section in
                VStack(alignment: .leading, spacing: 8) {
                    Text(section.label.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppTheme.textSecondary)
                    EditorField(label: section.label, text: $section.text, minHeight: 80)
                }
                .padding(14)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }
}

struct FlashcardsEditor: View {
    @Binding var cards: [Flashcard]

    var body: some View {
        VStack(spacing: 10) {
            ForEach($cards) { $card in
                let number = cards.firstIndex { $0.id == card.id } ?? 0
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Card \(number + 1)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        RemoveButton(label: "Delete card \(number + 1)") { cards.removeAll { $0.id == card.id } }
                    }
                    EditorField(label: "Question", text: $card.question)
                    EditorField(label: "Answer", text: $card.answer)
                }
                .padding(14)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            AddRowButton(title: "Add card") { cards.append(Flashcard(question: "", answer: "")) }
        }
    }
}

struct QuizEditor: View {
    @Binding var questions: [QuestionModel]

    var body: some View {
        VStack(spacing: 10) {
            ForEach($questions) { $question in
                let number = questions.firstIndex { $0.id == question.id } ?? 0
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Question \(number + 1)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                        RemoveButton(label: "Delete question \(number + 1)") {
                            questions.removeAll { $0.id == question.id }
                        }
                    }
                    EditorField(label: "Question", text: $question.text)

                    ForEach(question.options.indices, id: \.self) { i in
                        HStack(spacing: 8) {
                            Button {
                                question.correctAnswerIndex = i
                            } label: {
                                Image(systemName: question.correctAnswerIndex == i ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(question.correctAnswerIndex == i ? AppTheme.success : AppTheme.textSecondary)
                                    .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                            }
                            .accessibilityLabel("Mark option \(question.letter(for: i)) as correct")
                            .accessibilityAddTraits(question.correctAnswerIndex == i ? .isSelected : [])

                            EditorField(label: "Option \(question.letter(for: i))", text: Binding(
                                get: { question.options.indices.contains(i) ? question.options[i] : "" },
                                set: { if question.options.indices.contains(i) { question.options[i] = $0 } }))
                        }
                    }

                    EditorField(label: "Hint (optional)", text: Binding(
                        get: { question.hint ?? "" },
                        set: { question.hint = $0.isEmpty ? nil : $0 }))
                }
                .padding(14)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            AddRowButton(title: "Add question") {
                questions.append(QuestionModel(text: "", options: ["", "", "", ""], correctAnswerIndex: 0))
            }
        }
    }
}