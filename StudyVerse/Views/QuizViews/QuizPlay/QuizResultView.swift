//
//  QuizResultsView.swift
//  StudyVerse
//

import SwiftUI

// MARK: - "Done" action for the whole quiz flow
/// Leaves the whole quiz flow (back to the first screen).
/// Wrapped in a struct (like Apple's `dismiss`) so storing it in the environment doesn't cause extra redraws.
struct ExitQuizFlowAction {
    private let action: @MainActor () -> Void

    init(_ action: @escaping @MainActor () -> Void) {
        self.action = action
    }

    @MainActor
    func callAsFunction() {
        action()
    }
}

extension EnvironmentValues {
    /// Set in ContentView. If it isn't set (e.g. in a preview), the results screen just goes back one step.
    @Entry var exitQuizFlow: ExitQuizFlowAction? = nil
}

/// Screens 10 and 13: the results after finishing a quiz.
/// Also opened from Quiz history with `isReview: true`.
struct QuizResultsView: View {
    enum Kind {
        case group     // played in a group
        case channel   // assigned by a tutor in a channel
    }

    let quiz: QuizModel
    let result: QuizResultModel
    let kind: Kind
    /// true when opened from Quiz history (just goes back, no celebration).
    var isReview = false
    /// Group quizzes: shows the group's live ranking.
    var groupID: UUID? = nil

    @EnvironmentObject private var player: PlayerStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.exitQuizFlow) private var exitQuizFlow

    @State private var ringProgress: Double = 0
    @State private var levelProgress: Double = 0

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 16) {
                        header
                        scoreCard
                        statsGrid
                        if let groupID, !isReview {
                            GroupRankingCard(groupID: groupID)
                        }
                        rewardsCard
                        if !isReview {
                            levelCard
                        }
                        reviewSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 24)
                }

                Button(doneTitle) { done() }
                    .buttonStyle(.primaryAction)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
        .navigationBarBackButtonHidden(true)
        .onAppear {
            withAnimation(.easeOut(duration: isReview ? 0.5 : 0.9).delay(0.15)) {
                ringProgress = Double(result.percentage) / 100
            }
            withAnimation(.easeOut(duration: 0.9).delay(0.4)) {
                levelProgress = player.level.progress
            }
        }
        .sensoryFeedback(.success, trigger: ringProgress) { old, new in
            !isReview && old == 0 && (new >= 0.7 || leveledUp)
        }
    }

    // MARK: - Mascot + message
    private var header: some View {
        VStack(spacing: 8) {
            MascotImage(size: 88)
            Text(headline)
                .font(.system(size: 26, weight: .bold))
            Text(result.quizTitle)
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
            if isReview {
                Text("Taken \(result.completedAt.formatted(.dateTime.month(.abbreviated).day().hour().minute()))")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var headline: String {
        if result.isPerfect { return "Perfect score!" }
        switch result.percentage {
        case 70...: return "Great job!"
        case 40..<70: return "Nice effort!"
        default: return "Keep practicing!"
        }
    }

    // MARK: - Ring + points
    private var scoreCard: some View {
        HStack(spacing: 20) {
            ZStack {
                Circle()
                    .stroke(Theme.disabled, lineWidth: 12)
                Circle()
                    .trim(from: 0, to: ringProgress)
                    .stroke(Theme.indigo, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(result.percentage)%")
                        .font(.system(size: 26, weight: .bold))
                        .monospacedDigit()
                    Text("score")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                }
            }
            .frame(width: 112, height: 112)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Score \(result.percentage) percent")

            VStack(alignment: .leading, spacing: 4) {
                Text("\(result.points)")
                    .font(.system(size: 36, weight: .bold))
                    .monospacedDigit()
                Text("points")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
                Text("\(result.correctCount) of \(result.totalQuestions) correct")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.top, 4)
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 0)
        }
        .card(padding: 18)
    }

    // MARK: - Correct / wrong / skipped / time / hints
    private var statsGrid: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                FactTile(value: "\(result.correctCount)", label: "Correct")
                FactTile(value: "\(result.wrongCount)", label: "Wrong")
                FactTile(value: "\(result.unansweredCount)", label: "Skipped")
            }
            HStack(spacing: 10) {
                FactTile(value: "\(Int(result.averageTime.rounded()))s", label: "Avg / question")
                FactTile(value: "\(result.hintsUsed)", label: "Hints used")
            }
        }
    }

    // MARK: - XP + coins (with where each came from)
    private var hintCoinsSpent: Int {
        CoinRules.hintSpending(for: result, hintCost: quiz.hintCost)
    }

    private var rewardsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isReview ? "EARNED" : "REWARDS")
                .font(.system(size: 13, weight: .bold))
                .tracking(0.6)

            HStack(spacing: 10) {
                RewardChip(systemImage: "sparkles", text: "+\(result.xpEarned) XP", color: Theme.sky)
                RewardChip(systemImage: "dollarsign.circle.fill", text: "+\(result.coinsEarned) coins", color: Theme.yellow)
            }

            if let items = result.xpBreakdown?.items, !items.isEmpty {
                BreakdownBox(
                    title: "XP",
                    rows: items.map { BreakdownBox.Row(label: $0.label, value: "+\($0.amount)") }
                )
            }

            let coinRows = (result.coinBreakdown?.items ?? []).map {
                BreakdownBox.Row(label: $0.label, value: "+\($0.amount)")
            } + (hintCoinsSpent > 0
                 ? [BreakdownBox.Row(label: "Spent on hints", value: "−\(hintCoinsSpent)", isSpending: true)]
                 : [])

            if !coinRows.isEmpty {
                BreakdownBox(title: "Coins", rows: coinRows)
            }

            if !isReview {
                Text("You now have \(player.coins) coins")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    // MARK: - Level + progress to the next one
    /// The XP was already added when the quiz finished, so "before" = now − this quiz's XP.
    private var leveledUp: Bool {
        player.level.level > XPLevels.level(forXP: max(0, player.xp - result.xpEarned))
    }

    private var levelCard: some View {
        let info = player.level

        return VStack(alignment: .leading, spacing: 12) {
            if leveledUp {
                Label("Level up! You reached Level \(info.level)", systemImage: "arrow.up.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .background(Theme.yellow, in: Capsule())
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Level \(info.level)")
                    .font(.system(size: 20, weight: .bold))
                Text(info.title)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text("\(info.totalXP) XP")
                    .font(.system(size: 14, weight: .semibold))
                    .monospacedDigit()
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.disabled)
                    Capsule()
                        .fill(Theme.indigo)
                        .frame(width: geometry.size.width * levelProgress)
                }
            }
            .frame(height: 10)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Level progress")
            .accessibilityValue("\(Int((info.progress * 100).rounded())) percent")

            Text("\(info.xpToNext) XP to Level \(info.level + 1)")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    // MARK: - Question by question
    private var reviewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Review answers")
                .font(.system(size: 20, weight: .bold))
                .padding(.top, 6)

            ForEach(Array(result.questionResults.enumerated()), id: \.element.id) { index, record in
                if let question = quiz.questions.first(where: { $0.id == record.questionID }) {
                    ReviewRow(number: index + 1, question: question, record: record)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Done
    private var doneTitle: String {
        if isReview { return "Back to history" }
        return kind == .group ? "Back to Group Quiz" : "Back to channel"
    }

    private func done() {
        if !isReview, let exitQuizFlow {
            exitQuizFlow()
        } else {
            dismiss()
        }
    }
}

// MARK: - Colors for right / wrong
private enum ResultColors {
    static var correct: Color { Color(light: "#1F8045", dark: "#6FD49A") }
    static var wrong: Color { Color(light: "#B3261E", dark: "#FF8A80") }
}

// MARK: - White box listing where XP or coins came from
struct BreakdownBox: View {
    struct Row: Identifiable {
        let id = UUID()
        let label: String
        let value: String
        var isSpending = false
    }

    let title: String
    let rows: [Row]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.muted)

            ForEach(rows) { row in
                HStack {
                    Text(row.label)
                    Spacer()
                    Text(row.value)
                        .fontWeight(.bold)
                        .monospacedDigit()
                        .foregroundStyle(row.isSpending ? ResultColors.wrong : Theme.indigo)
                }
                .font(.system(size: 14))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - "+30 XP" chip
struct RewardChip: View {
    let systemImage: String
    let text: String
    let color: Color

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.system(size: 15, weight: .bold))
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(color, in: Capsule())
    }
}

// MARK: - One reviewed question
struct ReviewRow: View {
    let number: Int
    let question: QuestionModel
    let record: QuestionResult

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: statusIcon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(statusColor)

                Text("\(number). \(question.text)")
                    .font(.system(size: 15, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                Text("+\(record.points)")
                    .font(.system(size: 13, weight: .bold))
                    .monospacedDigit()
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(AppTheme.surface, in: Capsule())
            }

            answerLine(label: "Your answer", text: yourAnswer, color: yourAnswerColor)

            if !record.isCorrect {
                answerLine(label: "Correct answer", text: correctAnswer, color: ResultColors.correct)
            }

            if record.usedHint {
                Label("Hint used", systemImage: "lightbulb.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .card(padding: 14)
        .accessibilityElement(children: .combine)
    }

    private func answerLine(label: String, text: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var statusIcon: String {
        if record.isCorrect { return "checkmark.circle.fill" }
        return record.wasAnswered ? "xmark.circle.fill" : "minus.circle.fill"
    }

    private var statusColor: Color {
        if record.isCorrect { return ResultColors.correct }
        return record.wasAnswered ? ResultColors.wrong : Theme.muted
    }

    private var yourAnswerColor: Color {
        if record.isCorrect { return ResultColors.correct }
        return record.wasAnswered ? ResultColors.wrong : Theme.muted
    }

    private var yourAnswer: String {
        guard let selected = record.selectedIndex,
              question.options.indices.contains(selected) else { return "No answer" }
        return "\(question.letter(for: selected)). \(question.options[selected])"
    }

    private var correctAnswer: String {
        let index = question.correctAnswerIndex
        guard question.options.indices.contains(index) else { return "" }
        return "\(question.letter(for: index)). \(question.options[index])"
    }
}

// MARK: - Previews (sample data only shows here, never in the app)
#Preview("Group") {
    let quiz = QuizModel.sample
    return NavigationStack {
        QuizResultsView(quiz: quiz, result: QuizResultModel.sample(for: quiz), kind: .group)
    }
    .environmentObject(PlayerStore(coins: 12, xp: 140))
}

#Preview("Level up") {
    let quiz = QuizModel.sample
    // 90 XP before + this quiz's XP crosses 100 → Level 2.
    let result = QuizResultModel.sample(for: quiz)
    return NavigationStack {
        QuizResultsView(quiz: quiz, result: result, kind: .channel)
    }
    .environmentObject(PlayerStore(coins: 12, xp: 90 + result.xpEarned))
}

#Preview("From history") {
    let quiz = QuizModel.sample
    return NavigationStack {
        QuizResultsView(quiz: quiz, result: QuizResultModel.sample(for: quiz), kind: .channel, isReview: true)
    }
    .environmentObject(PlayerStore(coins: 12))
}
