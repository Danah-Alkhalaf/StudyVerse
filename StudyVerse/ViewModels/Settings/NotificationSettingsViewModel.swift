//
//  NotificationSettingsViewModel.swift
//  StudyVerse
//
//  Branch: feature/notifications
//  Owner: Fatima Hajeeh
//
//  Saves the toggles, asks iOS for permission the first time something is
//  switched on, and reschedules the local reminders.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import SwiftUI
import Combine

@MainActor
final class NotificationSettingsViewModel: ObservableObject {
    @Published var settings: NotificationSettings
    @Published var feedback: FeedbackMessage?

    private let service = NotificationService.shared
    private let db = Firestore.firestore()
    private var upcomingQuizzes: [QuizReminder] = []
    private var streak = 0

    init(settings: NotificationSettings? = nil) {
        self.settings = settings ?? NotificationSettings.load()
    }

    /// Call when the screen appears.
    func onAppear() async {
        await service.refreshStatus()
        await loadContext()
    }

    /// Call whenever any setting changes.
    func settingsChanged() async {
        settings.save()
        saveToCloud()

        if settings.anyEnabled {
            guard await service.requestAuthorizationIfNeeded() else {
                feedback = .error("Notifications are off", "Turn them on in Settings to get reminders.")
                return
            }
        }
        await service.reschedule(settings: settings, upcomingQuizzes: upcomingQuizzes, streak: streak)
    }

    // MARK: Private

    private func saveToCloud() {
        guard let uid = Auth.auth().currentUser?.uid,
              let data = try? Firestore.Encoder().encode(settings) else { return }
        Task { try? await db.collection("users").document(uid).collection("settings").document("notifications").setData(data) }
    }

    /// The streak and the quizzes still ahead, so the reminders can be rebuilt.
    private func loadContext() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let user = db.collection("users").document(uid)

        if let snapshot = try? await user.collection("progress").document("summary").getDocument(),
           let progress = try? snapshot.data(as: ProgressModel.self) {
            streak = progress.streak.current
        }
        if let snapshot = try? await user.collection("notifications")
            .whereField("kind", isEqualTo: AppNotificationKind.quizReminder.rawValue).getDocuments() {
            upcomingQuizzes = snapshot.documents
                .compactMap { try? $0.data(as: AppNotification.self).quiz }
                .filter { $0.dueDate > .now }
        }
    }
}
