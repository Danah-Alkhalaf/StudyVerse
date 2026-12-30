//
//  NotificationListViewModel.swift
//  StudyVerse
//
//  Branch: feature/notifications
//  Owner: Fatima Hajeeh
//
//  Live list of users/{uid}/notifications (newest first) with mark-as-read
//  and delete. Failures show an error banner.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import Combine

@MainActor
final class NotificationListViewModel: ObservableObject {
    enum State: Equatable { case loading, loaded, failed(String) }

    @Published private(set) var items: [AppNotification] = []
    @Published private(set) var state: State = .loading
    @Published var feedback: FeedbackMessage?

    private var listener: ListenerRegistration?
    private lazy var db = Firestore.firestore()      // created on first use, so previews never touch Firebase
    private let preview: Bool

    init(previewItems: [AppNotification]? = nil) {
        if let previewItems { items = previewItems; state = .loaded; preview = true } else { preview = false }
    }

    var unreadCount: Int { items.filter { !$0.isRead }.count }

    private var collection: CollectionReference? {
        guard let uid = Auth.auth().currentUser?.uid else { return nil }
        return db.collection("users").document(uid).collection("notifications")
    }

    func startListening() {
        guard !preview, listener == nil else { return }
        guard let collection else { state = .failed("Please sign in again."); return }
        state = .loading
        listener = collection.order(by: "createdAt", descending: true).limit(to: 100)
            .addSnapshotListener { [weak self] snapshot, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if error != nil {
                        self.state = .failed("Couldn't load your notifications. Check your connection and try again.")
                        return
                    }
                    self.items = (snapshot?.documents.compactMap { try? $0.data(as: AppNotification.self) } ?? [])
                        .filter { AppNotification.isDue($0.createdAt) }
                    self.state = .loaded
                }
            }
    }

    func retry() { stopListening(); startListening() }

    func stopListening() { listener?.remove(); listener = nil }

    func markRead(_ item: AppNotification) async {
        guard !item.isRead, !preview, let id = item.id, let collection else { return }
        do { try await collection.document(id).updateData(["isRead": true]) }
        catch { feedback = .error("Couldn't update the notification", "Check your connection and try again.") }
    }

    func delete(_ item: AppNotification) async {
        guard !preview, let id = item.id, let collection else { return }
        do { try await collection.document(id).delete() }
        catch { feedback = .error("Couldn't delete the notification", "Check your connection and try again.") }
    }

    deinit { listener?.remove() }
}
