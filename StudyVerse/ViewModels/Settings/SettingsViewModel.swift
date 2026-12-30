//
//  SettingsViewModel.swift
//  StudyVerse
//
//  Branch: Settings-View
//  Owner: Maira Zaman
//
//  Loads users/{uid}.settings, and saves every change automatically
//  (half a second after the last change) with a "Saved" toast.
//  Appearance and accent are applied to the whole app straight away.
//
//  Notification sound is also handed to NotificationService, which uses it
//  for every reminder (new ones and those already scheduled).
//

import Foundation
import Observation

@MainActor
@Observable
final class SettingsViewModel {
    enum State: Equatable { case loading, loaded, failed(String) }

    var state: State = .loading
    var banner: FeedbackMessage?
    var isSaving = false

    var theme: UserSettings.Theme = .light {
        didSet { guard isReady, theme != oldValue else { return }
                 AppAppearance.shared.theme = theme; scheduleSave() }
    }
    var accent: AccentOption = .teal {
        didSet { guard isReady, accent != oldValue else { return }
                 AppAppearance.shared.accent = accent; scheduleSave() }
    }
    var notifications = true {
        didSet { guard isReady, notifications != oldValue else { return }
                 NotificationService.shared.setPushEnabled(notifications); scheduleSave() }
    }
    var notificationSound = true {
        didSet { guard isReady, notificationSound != oldValue else { return }
                 NotificationService.shared.setSound(notificationSound); scheduleSave() }
    }

    private var isReady = false            // ignore didSet while loading
    private var saveTask: Task<Void, Never>?
    private let auth: AuthenticationService
    private let service: SettingsService

    init(previewSettings: UserSettings? = nil,
         auth: AuthenticationService? = nil,
         service: SettingsService? = nil) {
        self.auth = auth ?? .shared
        self.service = service ?? .shared
        if let previewSettings { fill(from: previewSettings) }
    }

    // MARK: Load

    func load() async {
        if state != .loaded { state = .loading }
        do {
            let user = try await auth.fetchCurrentUser()
            // apply first: it upgrades old accounts, so the screen shows what is saved
            fill(from: AppAppearance.shared.apply(user.settings))
        } catch {
            state = .failed((error as? LocalizedError)?.errorDescription
                            ?? "Couldn't load your settings. Please try again.")
        }
    }

    private func fill(from settings: UserSettings) {
        isReady = false
        theme = settings.theme
        accent = AccentOption(saved: settings.accentColor)
        notifications = settings.notifications
        notificationSound = settings.notificationSound
        state = .loaded
        isReady = true
    }

    // MARK: Save

    /// What gets written to Firestore.
    var currentSettings: UserSettings {
        var settings = UserSettings(theme: theme,
                                    accentColor: accent.rawValue,
                                    notifications: notifications)
        settings.notificationSound = notificationSound
        return settings
    }

    /// Waits until the user stops changing things, then saves once.
    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(600)) } catch { return }
            await self?.save()
        }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await service.save(currentSettings)
            banner = .success("Saved")
        } catch {
            banner = .error("Couldn't save. Try again.")
        }
    }
}
