//
//  ProfileViewModel.swift
//  StudyVerse
//
//  Branch: Profile-View
//  Owner: Maira Zaman
//
//  Loads the logged-in user's users/{uid} document for ProfileView and
//  handles Log out. States: loading -> loaded(user) or failed(message).
//  No coins / XP / level here (those are on Fatima's screens).
//

import Foundation
import Observation
import Combine

@MainActor
@Observable
final class ProfileViewModel {
    enum State: Equatable {
        case loading
        case loaded(UserModel)
        case failed(String)
    }

    var state: State = .loading
    var banner: FeedbackMessage?

    private let auth: AuthenticationService

    /// Pass `previewUser` for SwiftUI previews / tests; leave nil for real data.
    init(previewUser: UserModel? = nil, auth: AuthenticationService? = nil) {
        self.auth = auth ?? .shared
        if let previewUser { state = .loaded(previewUser) }
    }

    var user: UserModel? {
        if case .loaded(let user) = state { return user }
        return nil
    }

    func load() async {
        if user == nil { state = .loading }
        do {
            let user = try await auth.fetchCurrentUser()
            state = .loaded(user)
            AppAppearance.shared.apply(user.settings)      // their saved theme
        } catch {
            // Keep showing old data if we had it; only show the error screen
            // when there is nothing to show.
            let message = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't load your profile. Please try again."
            if user == nil {
                state = .failed(message)
            } else {
                banner = .error("Couldn't refresh your profile", message)
            }
        }
    }

    /// Called by AvatarCustomizationView after a save, so the new avatar
    /// shows right away without reloading.
    func updateAvatar(_ avatar: AvatarConfig) {
        guard var user else { return }
        user.avatar = avatar
        state = .loaded(user)
    }

    func updatePet(_ pet: PetConfig) {
        guard var user else { return }
        user.pet = pet
        state = .loaded(user)
    }

    /// Called after a purchase so the next screen opened sees the new item.
    func addOwnedItem(_ itemID: String) {
        guard var user, !user.ownedItems.contains(itemID) else { return }
        user.ownedItems.append(itemID)
        state = .loaded(user)
    }

    /// Returns true when logged out (the app then shows WelcomeView).
    func logOut() -> Bool {
        do {
            try auth.logOut()
            return true
        } catch {
            banner = .error("Couldn't log out. Please try again.")
            return false
        }
    }
}
