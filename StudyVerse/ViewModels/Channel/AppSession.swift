//
//  AppSession.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf (integration)
//
//  Decides which part of the app to show: loading, the Welcome / log in
//  screens, or the main tabs. On launch it restores the Firebase session, so
//  people stay logged in.
//

import Foundation
import Observation

@MainActor
@Observable
final class AppSession {
    enum State {
        case loading
        case loggedOut
        case loggedIn(UserModel)
    }

    var state: State = .loading
    /// True right after a password change, so Log In can say "Password updated".
    var passwordJustChanged = false

    /// Call once when the app starts.
    func restore() async {
        guard AuthenticationService.shared.isLoggedIn else {
            state = .loggedOut
            return
        }
        do {
            let user = try await AuthenticationService.shared.fetchCurrentUser()
            if user.status.canLogIn {
                didLogIn(user)
            } else {
                // e.g. a tutor who is still pending / was rejected
                try? AuthenticationService.shared.logOut()
                state = .loggedOut
            }
        } catch {
            state = .loggedOut
        }
    }

    func didLogIn(_ user: UserModel) {
        passwordJustChanged = false
        AppAppearance.shared.apply(user.settings)
        state = .loggedIn(user)
    }

    func didLogOut(passwordChanged: Bool = false) {
        passwordJustChanged = passwordChanged
        state = .loggedOut
    }
}
