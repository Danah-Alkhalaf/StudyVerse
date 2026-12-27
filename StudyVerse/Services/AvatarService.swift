//
//  AvatarService.swift
//  StudyVerse
//
//  Branch: Avatar-Customization
//  Owner: Maira Zaman
//
//  Saves the avatar map inside users/{uid} (only that field, nothing else in
//  the user document is touched) and reads the coin balance from Fatima's
//  ProgressModel in users/{uid}/progress/summary.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class AvatarService {
    static let shared = AvatarService()

    // Computed so previews never touch Firestore unless they save.
    private var db: Firestore { Firestore.firestore() }

    func save(_ avatar: AvatarConfig) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw AuthError.notLoggedIn }
        do {
            let fields = try Firestore.Encoder().encode(avatar)
            try await db.collection("users").document(uid).updateData(["avatar": fields])
            AvatarCache.shared.set(avatar, for: uid)      // shows on every screen straight away
        } catch {
            throw Self.friendly(error)
        }
    }

    /// Coins from users/{uid}/progress/summary (0 if the document is missing).
    func fetchCoinBalance() async throws -> Int {
        guard let uid = Auth.auth().currentUser?.uid else { throw AuthError.notLoggedIn }
        do {
            let snapshot = try await db.collection("users").document(uid)
                .collection("progress").document("summary").getDocument()
            guard snapshot.exists else { return 0 }
            return try snapshot.data(as: ProgressModel.self).coins.balance   // Fatima's model
        } catch {
            throw Self.friendly(error)
        }
    }

    private static func friendly(_ error: Error) -> AuthError {
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain,
           nsError.code == FirestoreErrorCode.unavailable.rawValue {
            return .network
        }
        return AuthError.from(error)
    }
}
