//
//  TutorHomeViewModel.swift
//  StudyVerse
//
//  Branch: feature/tutor-home
//  Owner: Fatima Hajeeh
//
//  Live data for the tutor home screen:
//  - users/{uid}                  -> tutor name
//  - leaderboard (top 5 by xp)    -> "My Students Leaderboard"
//  - users/{uid}/notifications    -> unread count for the bell badge
//  Listeners start when a user is signed in, and stop when the screen goes away.
//
//  TODO (team integration): only show students from this tutor's channels
//  once Dana's channel membership is available.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import Combine

@MainActor
final class TutorHomeViewModel: ObservableObject {
    @Published private(set) var topStudents: [StudentRank] = []
    @Published private(set) var unreadCount = 0
    @Published private(set) var username = "Tutor"
    @Published private(set) var isLoading = true
    @Published var feedback: FeedbackMessage?

    private var listeners: [ListenerRegistration] = []
    private var authHandle: AuthStateDidChangeListenerHandle?
    private let isPreview: Bool
    private lazy var db = Firestore.firestore()       // created on first use, so previews never touch Firebase

    /// Pass sample data for previews, leave nil for real data.
    init(previewStudents: [StudentRank]? = nil, unreadCount: Int = 0, username: String = "Tutor") {
        isPreview = previewStudents != nil
        if let previewStudents {
            topStudents = previewStudents
            isLoading = false
        }
        self.unreadCount = unreadCount
        self.username = username
    }

    func startListening() {
        guard !isPreview, authHandle == nil else { return }
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                guard let self else { return }
                self.removeDataListeners()
                if let user { self.attach(user) } else { self.reset() }
            }
        }
    }

    func stopListening() {
        if let authHandle { Auth.auth().removeStateDidChangeListener(authHandle) }
        authHandle = nil
        removeDataListeners()
    }

    private func removeDataListeners() {
        listeners.forEach { $0.remove() }
        listeners.removeAll()
    }

    private func reset() {
        topStudents = []; unreadCount = 0; username = "Tutor"; isLoading = false
    }

    private func attach(_ user: User) {
        let userRef = db.collection("users").document(user.uid)
        isLoading = true

        // Name: Firestore profile first, then the Auth display name.
        if let name = user.displayName, !name.isEmpty { username = name }
        userRef.getDocument { [weak self] snapshot, _ in
            let data = snapshot?.data() ?? [:]
            let name = (data["name"] ?? data["fullName"] ?? data["displayName"]) as? String
            guard let name, !name.isEmpty else { return }
            Task { @MainActor in self?.username = name }
        }

        // Top 5 students by total XP
        listeners.append(db.collection("leaderboard")
            .order(by: "xp", descending: true).limit(to: 5)
            .addSnapshotListener { [weak self] snapshot, error in
                Task { @MainActor in
                    guard let self else { return }
                    self.isLoading = false
                    if error != nil {
                        self.feedback = .error("Couldn't load your students", "Check your connection and try again.")
                        return
                    }
                    self.topStudents = snapshot?.documents.compactMap { StudentRank(document: $0, xpField: "xp") } ?? []
                }
            })

        // Unread count for the bell badge
        listeners.append(userRef.collection("notifications")
            .whereField("isRead", isEqualTo: false)
            .addSnapshotListener { [weak self] snapshot, _ in
                Task { @MainActor in self?.unreadCount = snapshot?.documents.count ?? 0 }
            })
    }
}
