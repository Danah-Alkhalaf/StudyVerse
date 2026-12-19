//
//  QuizHistoryView.swift
//  StudyVerse
//
//  Created by Noori on 25/11/2026.
//
//  Student page: every quiz they've finished (group and channel), saved to
//  their account. Tap one to see their answers again.
//  Opened from the Group Quiz screen ("Quiz history").
//

import SwiftUI

struct QuizHistoryView: View {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "All"
        case group = "Group"
        case channel = "Channel"

        var id: Self { self }

        var mode: QuizAttempt.Mode? {
            switch self {
            case .all: return nil
            case .group: return .group
            case .channel: return .channel
            }
        }
    }

    @ObservedObject var history: QuizHistoryStore
    @State private var filter: Filter = .all
    @State private var selected: QuizAttempt?

    private var shown: [QuizAttempt] { history.attempts(mode: filter.mode) }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                QuizScreenHeader(title: "Quiz history")
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if history.isEmpty {
                            if history.isLoaded {
                                EmptyHistoryCard()
                                    .padding(.top, 40)
                            } else {
                                ProgressView()
                                    .tint(Theme.indigo)
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, 60)
                            }
                        } else {
                            summaryCard

                            Picker("Show", selection: $filter) {
                                ForEach(Filter.allCases) { filter in
                                    Text(filter.rawValue).tag(filter)
                                }
                            }
                            .pickerStyle(.segmented)

                            if shown.isEmpty {
                                Text(filter == .group ? "No group quizzes yet." : "No channel quizzes yet.")
                                    .font(.system(size: 15))
                                    .foregroundStyle(Theme.muted)
                                    .frame(maxWidth: .infinity)
                                    .padding(.top, 24)
                            } else {
                                VStack(spacing: 10) {
                                    ForEach(shown) { attempt in
                                        Button {
                                            selected = attempt
                                        } label: {
                                            HistoryRow(attempt: attempt)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 24)
                }
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
        .navigationDestination(item: $selected) { attempt in
            QuizResultsView(
                quiz: attempt.quiz,
                result: attempt.result,
                kind: attempt.mode == .group ? .group : .channel,
                isReview: true
            )
        }
    }

    // MARK: - Totals (follow the filter)
    private var summaryCard: some View {
        let results = shown.map(\.result)
        let average = results.isEmpty
            ? 0
            : Int((Double(results.map(\.percentage).reduce(0, +)) / Double(results.count)).rounded())
        let best = results.map(\.percentage).max() ?? 0
        let totalXP = results.map(\.xpEarned).reduce(0, +)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                FactTile(value: "\(results.count)", label: "Quizzes")
                FactTile(value: "\(average)%", label: "Average")
                FactTile(value: "\(best)%", label: "Best")
            }
            Label("\(totalXP) XP earned", systemImage: "sparkles")
                .font(.system(size: 14, weight: .semibold))
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(Theme.sky, in: Capsule())
        }
    }
}

// MARK: - One finished quiz
struct HistoryRow: View {
    let attempt: QuizAttempt

    private var result: QuizResultModel { attempt.result }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Theme.disabled, lineWidth: 5)
                Circle()
                    .trim(from: 0, to: Double(result.percentage) / 100)
                    .stroke(Theme.indigo, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(result.percentage)%")
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
            }
            .frame(width: 50, height: 50)

            VStack(alignment: .leading, spacing: 3) {
                Text(result.quizTitle)
                    .font(.system(size: 16, weight: .bold))
                    .lineLimit(1)
                Text(attempt.subtitle)
                    .font(.system(size: 13, weight: .semibold))
                Text(result.completedAt.formatted(.dateTime.month(.abbreviated).day().hour().minute()))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text("\(result.points) pts")
                    .font(.system(size: 15, weight: .bold))
                    .monospacedDigit()
                Text("\(result.correctCount)/\(result.totalQuestions) correct")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.muted)
        }
        .card(padding: 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows your answers")
    }
}

// MARK: - Nothing yet (no card background)
struct EmptyHistoryCard: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 24, weight: .semibold))
                .frame(width: 60, height: 60)
                .background(Theme.mint, in: Circle())

            Text("No quizzes yet")
                .font(.system(size: 18, weight: .bold))

            Text("Quizzes you finish in groups and channels will show up here.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
    }
}

// MARK: - Previews (sample data only shows here, never in the app)
#Preview("With history") {
    NavigationStack { QuizHistoryView(history: QuizHistoryStore(previewAttempts: QuizAttempt.previewSamples())) }
        .environmentObject(PlayerStore())
}

#Preview("Empty") {
    NavigationStack { QuizHistoryView(history: QuizHistoryStore(previewAttempts: [])) }
        .environmentObject(PlayerStore())
}
