//
//  QuizInsightsCard.swift
//  StudyVerse
//
//  Branch: feature/study-plan
//  Owner: Fatima Hajeeh
//
//  Practice quiz accuracy and weak topics, from the last attempt of each lesson
//  (users/{uid}/lessons). Loads its own data, so any screen can show it:
//      QuizInsightsCard()
//

import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct QuizInsightsCard: View {
    private struct Topic: Identifiable {
        let id: String
        let title: String
        let correct: Int
        let total: Int
        var percent: Int { total == 0 ? 0 : Int((Double(correct) / Double(total) * 100).rounded()) }
    }

    @State private var topics: [Topic] = []
    @State private var isLoading = true

    private var accuracy: Int {
        let total = topics.reduce(0) { $0 + $1.total }
        guard total > 0 else { return 0 }
        return Int((Double(topics.reduce(0) { $0 + $1.correct }) / Double(total) * 100).rounded())
    }

    /// Under 70%, weakest first.
    private var weakTopics: [Topic] {
        Array(topics.filter { $0.percent < 70 }.sorted { $0.percent < $1.percent }.prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Quiz accuracy").font(.title3.bold())
                Spacer()
                if !topics.isEmpty { Text("\(accuracy)%").font(.title3.bold()).foregroundStyle(AppTheme.accent) }
            }
            if isLoading {
                ProgressView().tint(AppTheme.primary)
            } else if topics.isEmpty {
                Text("Take a practice quiz in Courses to see your accuracy and weak topics.")
                    .font(.subheadline).foregroundStyle(AppTheme.textSecondary)
            } else {
                XPBar(progress: Double(accuracy) / 100)
                if weakTopics.isEmpty {
                    Text("No weak topics. Keep it up!").font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                } else {
                    Text("Topics to review").font(.subheadline.weight(.semibold))
                    ForEach(weakTopics) { topic in
                        HStack {
                            Text(topic.title).font(.subheadline).lineLimit(1)
                            Spacer()
                            Text("\(topic.percent)%").font(.subheadline.bold()).foregroundStyle(AppTheme.error)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .foregroundStyle(AppTheme.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .task { await load() }
    }

    private func load() async {
        defer { isLoading = false }
        guard let uid = Auth.auth().currentUser?.uid,
              let snapshot = try? await Firestore.firestore().collection("users").document(uid)
                .collection("lessons").getDocuments() else { return }
        topics = snapshot.documents.compactMap { document in
            guard let lesson = try? document.data(as: LessonModel.self),
                  let attempt = lesson.progress.lastAttempt, attempt.questionCount > 0 else { return nil }
            return Topic(id: document.documentID, title: lesson.title,
                         correct: attempt.correctCount, total: attempt.questionCount)
        }
    }
}
