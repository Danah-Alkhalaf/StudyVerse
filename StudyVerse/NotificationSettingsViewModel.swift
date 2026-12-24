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

    init(settings: NotificationSettings? = nil) {
        self.settings = settings ?? NotificationSettings.load()
    }

    /// Call when the screen appears.
    func onAppear() async {
        await service.refreshStatus()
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
        await service.refreshReminders(keepingHourReminders: false)
    }

    // MARK: Private

    private func saveToCloud() {
        guard let uid = Auth.auth().currentUser?.uid,
              let data = try? Firestore.Encoder().encode(settings) else { return }
        Task { try? await db.collection("users").document(uid).collection("settings").document("notifications").setData(data) }
    }
}
