//
//  FlashcardsView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Tap a card to flip it, then choose "Got it" or "Review again".
//  Cards marked "Review again" are collected, and at the end of the deck
//  the student can go through just those cards again.
//  Progress = how many cards of the full deck they got through.
//

import SwiftUI

struct FlashcardsView: View {
    let lesson: LessonModel
    /// Called with the number of cards of the full deck the student has gone through.
    var onProgress: (Int) -> Void

    @State private var deck: [Flashcard] = []
    @State private var index = 0
    @State private var isFlipped = false
    @State private var missed: [Flashcard] = []
    @State private var isReviewRound = false
    @State private var isFinished = false
    @State private var gotItCount = 0

    private var total: Int { lesson.flashcards.count }
    private var reviewedPercent: Int {
        guard total > 0 else { return 0 }
        return Int((min(Double(lesson.progress.flashcardsSeen) / Double(total), 1) * 100).rounded())
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppTheme.spacing) {
                if isFinished {
                    finishedCard
                } else if index < deck.count {
                    header
                    card(deck[index])
                    buttons
                }
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 24)
        }
        .onAppear {
            if deck.isEmpty { deck = lesson.flashcards }
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(spacing: 8) {
            HStack {
                Text(isReviewRound ? "Review \(index + 1) of \(deck.count)" : "Card \(index + 1) of \(deck.count)")
                Spacer()
                Text("\(reviewedPercent)% reviewed")
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(AppTheme.textSecondary)

            CourseProgressBar(value: Double(index) / Double(max(deck.count, 1)), height: 6)
        }
    }

    private func card(_ card: Flashcard) -> some View {
        ZStack {
            face(label: "QUESTION", text: card.question)
                .opacity(isFlipped ? 0 : 1)
            face(label: "ANSWER", text: card.answer)
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                .opacity(isFlipped ? 1 : 0)
        }
        .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
        .onTapGesture { flip() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isFlipped ? "Answer: \(card.answer)" : "Question: \(card.question)")
        .accessibilityHint("Double tap to flip")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: isFlipped ? "Show question" : "Show answer") { flip() }
    }

    private func face(label: String, text: String) -> some View {
        VStack(spacing: 14) {
            Text(label)
                .font(.caption.bold())
                .tracking(0.8)
                .foregroundStyle(AppTheme.textSecondary)
            Text(text)
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
            Text("Tap to flip")
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 280)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            SecondaryButton(title: "Review again") { advance(gotIt: false) }
            SecondaryButton(title: "Got it") { advance(gotIt: true) }
        }
    }

    private var finishedCard: some View {
        VStack(spacing: 14) {
            Image(systemName: missed.isEmpty ? "checkmark.seal.fill" : "rectangle.stack")
                .font(.system(size: 40))
                .foregroundStyle(missed.isEmpty ? AppTheme.success : AppTheme.primary)
                .accessibilityHidden(true)

            Text(missed.isEmpty ? "All done!" : "Deck finished")
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)

            Text("You got \(gotItCount) of \(deck.count) cards.")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            if !missed.isEmpty {
                PrimaryButton(title: "Review \(missed.count) card\(missed.count == 1 ? "" : "s") again") {
                    start(with: missed, review: true)
                }
            }
            SecondaryButton(title: "Start over") {
                start(with: lesson.flashcards, review: false)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }

    // MARK: - Actions

    private func flip() {
        withAnimation(.easeInOut(duration: 0.35)) { isFlipped.toggle() }
    }

    private func advance(gotIt: Bool) {
        if gotIt { gotItCount += 1 } else { missed.append(deck[index]) }
        if !isReviewRound { onProgress(index + 1) }

        // Show the next card's question without the flip animation.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            isFlipped = false
            if index + 1 < deck.count {
                index += 1
            } else {
                isFinished = true
            }
        }
    }

    private func start(with cards: [Flashcard], review: Bool) {
        deck = cards
        missed = []
        index = 0
        gotItCount = 0
        isReviewRound = review
        isFlipped = false
        isFinished = false
    }
}
