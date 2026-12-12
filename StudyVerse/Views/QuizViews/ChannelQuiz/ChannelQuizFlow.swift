//
//  ChannelQuizFlow.swift
//  StudyVerse
//
//  Created by Noori on 12/12/2026.
//
//  Student: a quiz a tutor assigned in a channel, from details to results.
//  Danah's StudentMaterialView opens this full screen.
//
//   - coins and XP are the student's real ones (PlayerStore is connected)
//   - the result is saved to the channel, so the tutor sees it
//   - one attempt: once it's saved, the details screen shows "See your results"
//

import SwiftUI
import FirebaseFirestore

struct ChannelQuizFlow: View {
    let quiz: QuizModel
    let channel: ChannelModel
    let student: UserModel
    /// Closes the full-screen cover.
    let onClose: () -> Void

    @StateObject private var playerStore: PlayerStore
    @StateObject private var historyStore: QuizHistoryStore

    /// The student's saved attempt (nil = not taken yet).
    @State private var myAttempt: ChannelQuizAttempt?
    @State private var hasLoadedAttempt = false
    @State private var listener: ListenerRegistration?
    @State private var submitError: String?

    init(quiz: QuizModel, channel: ChannelModel, student: UserModel, onClose: @escaping () -> Void) {
        self.quiz = quiz
        self.channel = channel
        self.student = student
        self.onClose = onClose
        let name = student.username.isEmpty ? student.fullName : student.username
        _playerStore = StateObject(wrappedValue: PlayerStore(name: name))
        _historyStore = StateObject(wrappedValue: QuizHistoryStore(userID: student.id))
    }

    var body: some View {
        NavigationStack {
            QuizDetailsView(
                quiz: quiz,
                channelName: channel.name,
                tutorName: channel.tutorName,
                submittedResult: myAttempt?.result,
                isCheckingAttempt: !hasLoadedAttempt
            )
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
        }
        .environmentObject(playerStore)
        .environment(\.quizHistory, historyStore)
        .environment(\.exitQuizFlow, ExitQuizFlowAction { onClose() })
        // When the quiz ends, save the result to the channel for the tutor.
        .environment(\.submitQuizResult, SubmitQuizResultAction { result in
            await submit(result)
        })
        .onAppear(perform: start)
        .onDisappear(perform: stop)
        .alert("Couldn't send your result", isPresented: Binding(
            get: { submitError != nil },
            set: { if !$0 { submitError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(submitError ?? "")
        }
    }

    // MARK: - Listening

    private func start() {
        playerStore.connectToAccount()

        guard listener == nil, let uid = student.id, let channelID = channel.id else {
            hasLoadedAttempt = true
            return
        }
        listener = ChannelQuizResults.listenToMyAttempt(quizID: quiz.id, channelID: channelID, studentID: uid) { attempt in
            myAttempt = attempt
            hasLoadedAttempt = true
        }
    }

    private func stop() {
        listener?.remove()
        listener = nil
        playerStore.disconnect()
    }

    // MARK: - Saving

    private func submit(_ result: QuizResultModel) async {
        guard let channelID = channel.id else { return }
        do {
            try await ChannelQuizResults.submit(result, quizID: quiz.id, channelID: channelID, student: student)
        } catch {
            submitError = "Your tutor won't see this attempt. Check your connection. (\(error.localizedDescription))"
        }
    }
}
