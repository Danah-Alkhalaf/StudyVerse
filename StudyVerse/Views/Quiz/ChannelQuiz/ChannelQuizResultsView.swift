//
//  ChannelQuizResultsView.swift
//  StudyVerse
//
//  Created by Noori on 12/12/2026.
//
//  Tutor: how the channel did on an assigned quiz. Updates live as students submit.
//  Opened from Danah's AssignQuizView ("Results").
//

import SwiftUI
import FirebaseFirestore

struct ChannelQuizResultsView: View {
    let quiz: QuizModel
    let channel: ChannelModel
    /// The channel's students (to show who hasn't submitted yet).
    var members: [ChannelMemberModel] = []

    @State private var attempts: [ChannelQuizAttempt]
    @State private var isLoading: Bool
    @State private var loadError: String?
    @State private var listener: ListenerRegistration?

    /// `previewAttempts` is for previews only: it skips Firestore.
    init(quiz: QuizModel, channel: ChannelModel, members: [ChannelMemberModel] = [],
         previewAttempts: [ChannelQuizAttempt]? = nil) {
        self.quiz = quiz
        self.channel = channel
        self.members = members
        _attempts = State(initialValue: previewAttempts ?? [])
        _isLoading = State(initialValue: previewAttempts == nil)
        self.isPreview = previewAttempts != nil
    }

    private let isPreview: Bool

    private var analytics: QuizAnalytics {
        QuizAnalytics(quiz: quiz, results: attempts.map(\.result))
    }

    private var ranking: QuizRanking {
        QuizRanking(entries: attempts.map { QuizRanking.Entry(playerName: $0.studentName, result: $0.result) })
    }

    /// The ranking only has names, so find the student's uid for their avatar
    /// (nil if two students share a name: they keep their initials).
    private func studentID(named name: String) -> String? {
        let matches = attempts.filter { $0.studentName == name }
        return matches.count == 1 ? matches[0].studentID : nil
    }

    /// Students in the channel who haven't submitted.
    private var notSubmitted: [ChannelMemberModel] {
        let done = Set(attempts.map(\.studentID))
        return members.filter { member in
            guard let id = member.id else { return false }
            return !done.contains(id)
        }
    }

    private var classSize: Int { max(channel.memberCount, members.count) }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                QuizScreenHeader(title: "Results")
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        titleBlock

                        if isLoading {
                            ProgressView()
                                .tint(Theme.indigo)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 40)
                        } else if let loadError {
                            Label(loadError, systemImage: "exclamationmark.circle")
                                .scaledFont(size: 14, weight: .semibold)
                                .foregroundStyle(Theme.error)
                        } else if attempts.isEmpty {
                            emptyState
                        } else {
                            summaryTiles
                            rankingCard
                            questionsCard
                        }

                        if !isLoading, !notSubmitted.isEmpty {
                            notSubmittedCard
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
        .onAppear(perform: startListening)
        .onDisappear {
            listener?.remove()
            listener = nil
        }
    }

    // MARK: - Title
    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                Text(quiz.title)
                    .scaledFont(size: 24, weight: .bold)
                Spacer(minLength: 8)
                StatusPill(status: quiz.status())
            }
            Text("\(channel.name) · \(quiz.scheduleText())")
                .scaledFont(size: 14)
                .foregroundStyle(Theme.muted)
        }
    }

    // MARK: - Nobody yet (no card background)
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .scaledFont(size: 24, weight: .semibold)
                .frame(width: 60, height: 60)
                .background(Theme.mint, in: Circle())
            Text("No submissions yet")
                .scaledFont(size: 18, weight: .bold)
            Text("Results show up here as soon as students finish the quiz.")
                .scaledFont(size: 14)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    // MARK: - Submitted / average / pass rate
    private var summaryTiles: some View {
        let analytics = analytics

        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                FactTile(value: classSize > 0 ? "\(analytics.participantCount)/\(classSize)" : "\(analytics.participantCount)",
                         label: "Submitted")
                FactTile(value: "\(analytics.averagePercentage)%", label: "Average")
                FactTile(value: "\(analytics.passRate)%", label: "Passed")
            }
            HStack(spacing: 10) {
                FactTile(value: analytics.highestPercentage.map { "\($0)%" } ?? "–", label: "Highest")
                FactTile(value: analytics.lowestPercentage.map { "\($0)%" } ?? "–", label: "Lowest")
                FactTile(value: "\(analytics.perfectCount)", label: "Perfect")
            }
        }
    }

    // MARK: - Ranking
    private var rankingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("RANKING")
                .scaledFont(size: 13, weight: .bold)
                .tracking(0.6)

            VStack(spacing: 8) {
                ForEach(ranking.players) { player in
                    RankingRow(player: player, isMe: false, userID: studentID(named: player.name))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    // MARK: - Question by question
    private var questionsCard: some View {
        let analytics = analytics

        return VStack(alignment: .leading, spacing: 12) {
            Text("QUESTIONS")
                .scaledFont(size: 13, weight: .bold)
                .tracking(0.6)

            if let hardest = analytics.hardestQuestion, hardest.correctRate < 1 {
                Label("Hardest: \(hardest.question.text)", systemImage: "exclamationmark.triangle.fill")
                    .scaledFont(size: 14, weight: .semibold)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.yellow, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            ForEach(Array(analytics.questionStats.enumerated()), id: \.element.id) { index, stats in
                QuestionStatsRow(number: index + 1, stats: stats)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    // MARK: - Who hasn't submitted
    private var notSubmittedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("NOT SUBMITTED (\(notSubmitted.count))")
                .scaledFont(size: 13, weight: .bold)
                .tracking(0.6)

            ForEach(notSubmitted) { member in
                HStack(spacing: 10) {
                    SavedAvatarView(userID: member.id, size: 32) {
                        QuizAvatarView(initials: member.initials, size: 32)
                    }
                    Text(member.fullName)
                        .scaledFont(size: 15, weight: .semibold)
                    Spacer()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    // MARK: - Listening
    private func startListening() {
        guard !isPreview, listener == nil else { return }
        guard let channelID = channel.id else {
            isLoading = false
            return
        }
        listener = ChannelQuizResults.listenToAttempts(quizID: quiz.id, channelID: channelID) { items in
            attempts = items
            isLoading = false
            loadError = nil
        } onError: { error in
            isLoading = false
            loadError = "Couldn't load results. \(error.localizedDescription)"
        }
    }
}

// MARK: - One question's stats
struct QuestionStatsRow: View {
    let number: Int
    let stats: QuizAnalytics.QuestionStats

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text("\(number). \(stats.question.text)")
                    .scaledFont(size: 14, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(stats.difficulty.rawValue)
                    .scaledFont(size: 11, weight: .bold)
                    .padding(.horizontal, 8)
                    .frame(height: 22)
                    .background(difficultyColor, in: Capsule())
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.disabled)
                    Capsule()
                        .fill(Theme.indigo)
                        .frame(width: geometry.size.width * stats.correctRate)
                }
            }
            .frame(height: 8)

            Text("\(stats.correctPercentage)% correct · \(stats.correct) of \(stats.seen)"
                 + (stats.hintsUsed > 0 ? " · \(stats.hintsUsed) used a hint" : ""))
                .scaledFont(size: 12)
                .foregroundStyle(Theme.muted)
        }
        .padding(12)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var difficultyColor: Color {
        switch stats.difficulty {
        case .easy: return Theme.mint
        case .medium: return Theme.yellow
        case .hard: return Theme.errorBackground
        }
    }
}

// MARK: - Previews (sample data only shows here, never in the app)
#Preview("With results") {
    let quiz = QuizModel.sample
    let attempts = [
        ChannelQuizAttempt(studentID: "s1", studentName: "Sara Ahmed", result: QuizResultModel.sample(for: quiz)),
        ChannelQuizAttempt(studentID: "s2", studentName: "Omar Ali", result: QuizResultModel.sample(for: quiz))
    ]
    return NavigationStack {
        ChannelQuizResultsView(quiz: quiz, channel: .preview, previewAttempts: attempts)
    }
}

#Preview("No submissions") {
    NavigationStack {
        ChannelQuizResultsView(quiz: QuizModel.sample, channel: .preview, previewAttempts: [])
    }
}
