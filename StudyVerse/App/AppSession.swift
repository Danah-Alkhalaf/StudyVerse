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
//  While someone is logged in it also watches their users/{uid} document: if an
//  admin deactivates the account (status "suspended") or deletes it, the app logs
//  them out on the spot and Welcome explains why.
//

import Foundation
import Observation
import FirebaseFirestore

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
    /// Set when an admin deactivated or deleted the account while it was open.
    var forcedLogOutMessage: String?

    @ObservationIgnored private var accountListener: ListenerRegistration?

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
        forcedLogOutMessage = nil
        AppAppearance.shared.apply(user.settings)
        state = .loggedIn(user)
        watchAccount(uid: user.id)
    }

    func didLogOut(passwordChanged: Bool = false) {
        stopWatchingAccount()
        passwordJustChanged = passwordChanged
        state = .loggedOut
    }

    // MARK: - Deactivated by an admin

    /// Listens to users/{uid}. The admin's Deactivate writes status "suspended"
    /// (AdminService), which logs this user out right away instead of at the next launch.
    private func watchAccount(uid: String?) {
        stopWatchingAccount()
        guard let uid, !uid.isEmpty else { return }
        accountListener = Firestore.firestore().collection("users").document(uid)
            .addSnapshotListener { [weak self] snapshot, _ in
                guard let snapshot else { return }
                // Only trust a missing document when the server says so (not the offline cache).
                let deleted = !snapshot.exists && !snapshot.metadata.isFromCache
                let suspended = (snapshot.data()?["status"] as? String) == AccountStatus.suspended.rawValue
                guard deleted || suspended else { return }
                Task { @MainActor in
                    self?.forceLogOut(deleted
                        ? "Your account has been removed by an administrator."
                        : "Your account has been deactivated by an administrator. Please contact support.")
                }
            }
    }

    private func stopWatchingAccount() {
        accountListener?.remove()
        accountListener = nil
    }

    private func forceLogOut(_ message: String) {
        guard case .loggedIn = state else { return }
        stopWatchingAccount()
        try? AuthenticationService.shared.logOut()
        passwordJustChanged = false
        forcedLogOutMessage = message
        state = .loggedOut
    }
}
