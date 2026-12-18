//
//  GeneratedFlashcardsView.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 18/12/2026.
//


//
//  GeneratedFlashcardsView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf (Sprint 3)
//
//  The flashcards Gemini generated from a PDF, one card at a time.
//  Tap the card to flip it, use Previous / Next to move, and mark each card
//  "Got it" or "Study again". Cards marked "Study again" can be studied on
//  their own, and the deck can be shuffled.
//  - Tutor (GeneratedMaterialView): browse, or edit when isEditing is on.
//  - Student (StudentMaterialView): study mode.
//
//  Named GeneratedFlashcardsView because Malak's Courses already has a
//  FlashcardsView (Views/Courses/Lesson/FlashcardsView.swift).
//

import SwiftUI

struct GeneratedFlashcardsView: View {
    @Binding var cards: [Flashcard]
    var isEditing = false

    @State private var order: [String] = []        // card ids in study order
    @State private var position = 0
    @State private var isFlipped = false
    @State private var known: Set<String> = []

    private var deck: [Flashcard] {
        let byId = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let ordered = order.compactMap { byId[$0] }
        return ordered.count == cards.count ? ordered : cards
    }

    private var current: Flashcard? {
        deck.indices.contains(position) ? deck[position] : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CourseInfoChip(text: "AI generated · \(cards.count) card\(cards.count == 1 ? "" : "s")", style: .yellow)
                Spacer()
                if isEditing { CourseInfoChip(text: "Editing", style: .dark) }
            }

            if isEditing {
                FlashcardsEditor(cards: $cards)
            } else if cards.isEmpty {
                EmptyStateCard(systemImage: "rectangle.on.rectangle", title: "No flashcards",
                               message: "There are no flashcards for this material.")
            } else {
                progress
                if let current { cardView(current) }
                controls
                markButtons
                toolbar
            }
        }
        .onAppear(perform: resetOrder)
        .onChange(of: cards.map(\.id)) { _, _ in resetOrder() }
    }

    // MARK: - Pieces

    private var progress: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Card \(min(position + 1, deck.count)) of \(deck.count)")
                Spacer()
                Text("\(known.count) of \(cards.count) known")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppTheme.textSecondary)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppTheme.card)
                    Capsule().fill(AppTheme.primary)
                        .frame(width: geo.size.width * CGFloat(known.count) / CGFloat(max(cards.count, 1)))
                }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
        }
    }

    private func cardView(_ card: Flashcard) -> some View {
        ZStack {
            face(label: "QUESTION", text: card.question, hint: "Tap to see the answer")
                .opacity(isFlipped ? 0 : 1)
            face(label: "ANSWER", text: card.answer, hint: "Tap to see the question")
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                .opacity(isFlipped ? 1 : 0)
        }
        .frame(height: 280)
        .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
        .onTapGesture { flip() }
        .gesture(DragGesture(minimumDistance: 30).onEnded { value in
            if value.translation.width < -40 { move(1) } else if value.translation.width > 40 { move(-1) }
        })
        .overlay(alignment: .topTrailing) {
            if known.contains(card.id) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(AppTheme.success)
                    .padding(14)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isFlipped ? "Answer: \(card.answer)" : "Question: \(card.question)")
        .accessibilityHint("Double tap to flip")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Next card") { move(1) }
        .accessibilityAction(named: "Previous card") { move(-1) }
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

    private var controls: some View {
        HStack(spacing: 10) {
            roundButton("chevron.backward", label: "Previous card") { move(-1) }
                .disabled(position == 0)
            Spacer()
            roundButton("arrow.triangle.2.circlepath", label: "Flip card") { flip() }
            Spacer()
            roundButton("chevron.forward", label: "Next card") { move(1) }
                .disabled(position >= deck.count - 1)
        }
    }

    private var markButtons: some View {
        HStack(spacing: 10) {
            markButton("Study again", icon: "arrow.uturn.backward", isKnown: false)
            markButton("Got it", icon: "checkmark", isKnown: true)
        }
    }

    private var toolbar: some View {
        HStack(spacing: 16) {
            Button {
                withAnimation { order = cards.map(\.id).shuffled(); position = 0; isFlipped = false}
            } label: { Label("Shuffle", systemImage: "shuffle") }

            if !known.isEmpty && known.count < cards.count {
                Button {
                    withAnimation {
                        let missed = cards.map(\.id).filter { !known.contains($0) }
                        order = missed + cards.map(\.id).filter { known.contains($0) }
                        position = 0; isFlipped = false
                    }
                } label: { Label("Study missed first", systemImage: "arrow.uturn.backward") }
            }

            Spacer()

            Button {
                withAnimation { known = []; resetOrder() }
            } label: { Label("Restart", systemImage: "arrow.counterclockwise") }
        }
        .font(.caption.weight(.bold))
        .foregroundStyle(AppTheme.primary)
        .frame(minHeight: AppTheme.minTapSize)
    }

    private func roundButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.headline)
                .foregroundStyle(AppTheme.primary)
                .frame(width: AppTheme.minTapSize + 8, height: AppTheme.minTapSize + 8)
                .background(AppTheme.card, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func markButton(_ title: String, icon: String, isKnown: Bool) -> some View {
        Button {
            guard let current else { return }
            if isKnown { known.insert(current.id) } else { known.remove(current.id) }
            if position < deck.count - 1 { move(1) }
        } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(isKnown ? Color.white : AppTheme.primary)
                .frame(maxWidth: .infinity, minHeight: AppTheme.buttonHeight)
                .background(isKnown ? AppTheme.primary : AppTheme.card,
                            in: RoundedRectangle(cornerRadius: AppTheme.buttonRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actions

    private func flip() {
        withAnimation(.easeInOut(duration: 0.35)) { isFlipped.toggle() }
    }

    private func move(_ step: Int) {
        let next = position + step
        guard deck.indices.contains(next) else { return }
        isFlipped = false
        withAnimation(.easeInOut(duration: 0.2)) { position = next }
    }

    private func resetOrder() {
        order = cards.map(\.id)
        position = min(position, max(cards.count - 1, 0))
        known = known.intersection(Set(order))
        isFlipped = false
    }
}

#Preview {
    ScrollView {
        GeneratedFlashcardsView(cards: .constant([
            Flashcard(question: "What does a LEFT JOIN keep?", answer: "Every row from the left table."),
            Flashcard(question: "What does a primary key do?", answer: "Uniquely identifies each row."),
            Flashcard(question: "What does 2NF remove?", answer: "Partial dependencies.")
        ]))
        .padding()
    }
    .studyverseBackground()
}