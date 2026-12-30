//
//  TutorHomeViewModel.swift
//  StudyVerse
//
//  Branch: feature/tutor-home
//  Owner: Fatima Hajeeh
//
//  Live data for the tutor home screen:
//  - users/{uid}                  -> tutor name
//  - leaderboard (top 5 of the students in this tutor's channels) -> "My Students Leaderboard" (read once, 10 s timeout)
//  - users/{uid}/notifications    -> unread count for the bell badge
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
    private var loadTask: Task<Void, Never>?
    private var timeoutTask: Task<Void, Never>?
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
        loadTask?.cancel()
        timeoutTask?.cancel()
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

        // Top 5 students by total XP (one read, like the student leaderboard)
        loadLeaderboard()

        // Unread count for the bell badge
        listeners.append(userRef.collection("notifications")
            .whereField("isRead", isEqualTo: false)
            .addSnapshotListener { [weak self] snapshot, _ in
                Task { @MainActor in self?.unreadCount = snapshot?.documents.count ?? 0 }
            })
    }

    /// Reads the top 5 once. The spinner always stops: on success, on error,
    /// or after 10 seconds without an answer (e.g. a slow connection).
    func loadLeaderboard() {
        loadTask?.cancel()
        timeoutTask?.cancel()
        isLoading = true

        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard let self, !Task.isCancelled, self.isLoading else { return }
            self.isLoading = false
            self.feedback = .error("Students are taking long to load", "Check your connection, then pull down to refresh.")
        }

        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let uid = Auth.auth().currentUser?.uid ?? ""
                let ids = Set(try await TutorStudents.channels(ofTutor: uid).flatMap(\.memberIds))
                let documents = try await TutorStudents.leaderboard(of: ids)
                guard !Task.isCancelled else { return }
                let ranked = documents.compactMap { StudentRank(document: $0, xpField: "xp") }
                    .sorted { $0.xp > $1.xp }
                self.topStudents = Array(ranked.prefix(5))
            } catch {
                guard !Task.isCancelled else { return }
                print("❌ Tutor leaderboard:", error.localizedDescription)
                self.feedback = .error("Couldn't load your students", "Check your connection and try again.")
            }
            self.isLoading = false
            self.timeoutTask?.cancel()
        }
    }
}
