//
//  BlockList.swift
//  StudyVerse
//
//  Owner: Malak
//
//  The people YOU have blocked, kept live from Firestore:
//      users/{yourUid}/blocked/{blockedUid}  -> { blockedAt }
//  A subcollection, so saving the user profile never wipes it.
//
//  What blocking does (on your side only; the other person isn't told):
//   - your 1-to-1 chat with them is hidden from the chats list
//   - they don't appear in New Message or Create Group
//   - in groups you share, their messages show as "Message from a blocked user"
//   - their Contact Info shows "Unblock" instead of "Block"
//

import Foundation
import Observation
import FirebaseFirestore

@MainActor
@Observable
final class BlockList {
    static let shared = BlockList()

    private(set) var blockedIds: Set<String> = []

    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private var listeningFor: String?
    @ObservationIgnored private let db = Firestore.firestore()

    private init() {}

    private func collection(for uid: String) -> CollectionReference {
        db.collection("users").document(uid).collection("blocked")
    }

    /// Starts (or restarts, after switching account) listening for the current user.
    func start() {
        let uid = CurrentUser.id
        guard listeningFor != uid else { return }
        listener?.remove()
        blockedIds = []
        listeningFor = uid
        listener = collection(for: uid).addSnapshotListener { [weak self] snapshot, error in
            if let error {
                print("❌ Block list listener error:", error.localizedDescription)
                return
            }
            self?.blockedIds = Set(snapshot?.documents.map(\.documentID) ?? [])
        }
    }

    func isBlocked(_ userId: String) -> Bool {
        blockedIds.contains(userId)
    }

    func block(_ userId: String) async throws {
        let uid = CurrentUser.id
        guard userId != uid else { return }
        try await collection(for: uid).document(userId).setData(["blockedAt": FieldValue.serverTimestamp()])
        blockedIds.insert(userId)
    }

    func unblock(_ userId: String) async throws {
        try await collection(for: CurrentUser.id).document(userId).delete()
        blockedIds.remove(userId)
    }
}
