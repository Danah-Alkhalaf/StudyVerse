//
//  SavedAvatarView.swift
//  StudyVerse
//
//  Branch: Avatars-Everywhere
//  Owner: Maira Zaman
//
//  Shows any user's saved avatar (users/{uid}.avatar) from just their uid.
//  Until it has loaded, or when they have not saved one, the screen's own
//  initials circle is shown instead.
//
//  Usage:
//      SavedAvatarView(userID: entry.id, size: 40) { InitialsAvatar(name: entry.name) }
//

import SwiftUI
import Observation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// MARK: - Cache

/// Every avatar read so far, shared by all screens, so each user is read once.
@MainActor
@Observable
final class AvatarCache {
    static let shared = AvatarCache()

    /// An unset AvatarConfig means "read, but nothing saved".
    private var avatars: [String: AvatarConfig] = [:]
    @ObservationIgnored private var loading: Set<String> = []

    /// The signed-in user (nil in previews).
    static var currentUserID: String? {
        FirebaseApp.app() == nil ? nil : Auth.auth().currentUser?.uid
    }

    func avatar(for userID: String?) -> AvatarConfig? {
        userID.flatMap { avatars[$0] }
    }

    /// Used after the user saves their own avatar, so it changes everywhere.
    func set(_ avatar: AvatarConfig, for userID: String) {
        avatars[userID] = avatar
    }

    func load(_ userID: String?) async {
        guard let userID, !userID.isEmpty, FirebaseApp.app() != nil,
              avatars[userID] == nil, !loading.contains(userID) else { return }
        loading.insert(userID)
        defer { loading.remove(userID) }

        // A failed read is not stored, so it is tried again next time.
        guard let snapshot = try? await Firestore.firestore()
            .collection("users").document(userID).getDocument() else { return }
        let saved = (snapshot.data()?["avatar"] as? [String: Any]).flatMap {
            try? Firestore.Decoder().decode(AvatarConfig.self, from: $0)
        }
        // Keep a newer avatar that was saved while this was loading.
        if avatars[userID] == nil { avatars[userID] = saved ?? AvatarConfig() }
    }
}

// MARK: - View

struct SavedAvatarView<Initials: View>: View {
    let userID: String?
    let size: CGFloat
    @ViewBuilder var initials: () -> Initials

    var body: some View {
        ZStack {
            if let avatar = AvatarCache.shared.avatar(for: userID), !avatar.isUnset {
                UserAvatarView(name: "", avatar: avatar, size: size)
            } else {
                initials()
            }
        }
        .task(id: userID) { await AvatarCache.shared.load(userID) }
    }
}
