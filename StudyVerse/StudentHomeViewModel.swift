//
//  StudentHomeViewModel.swift
//  StudyVerse
//
//  Branch: feature/student-home-ui
//  Owner: Fatima Hajeeh
//
//  Live data for the home screen:
//  - users/{uid}/progress/summary   -> XP, level, streak, coins
//  - leaderboard (top 3 by xp)      -> preview card
//  - users/{uid}/studyTasks         -> next upcoming tasks
//  - users/{uid}/notifications      -> unread count for the bell badge
//  Listeners start when a user is signed in (auth state listener), so the
//  screen also works if the user signs in after it appears.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import Combine

@MainActor
final class StudentHomeViewModel: ObservableObject {
    @Published private(set) var progress: ProgressModel
    @Published private(set) var topThree: [LeaderboardEntry] = []
    @Published private(set) var upcomingTasks: [StudyTask] = []
    @Published private(set) var unreadCount: Int = 0
    @Published private(set) var username: String = "Student"
    @Published var feedback: FeedbackMessage?

    private var listeners: [ListenerRegistration] = []
    private var authHandle: AuthStateDidChangeListenerHandle?
    private let isPreview: Bool

    /// Created only when first used, so previews never touch Firebase.
    private lazy var db = Firestore.firestore()

    /// Pass sample data for previews, leave nil for real data.
    init(progress: ProgressModel? = nil,
         topThree: [LeaderboardEntry] = [],
         upcomingTasks: [StudyTask] = [],
         unreadCount: Int = 0,
         username: String? = nil) {
        self.isPreview = progress != nil
        self.progress = progress ?? ProgressModel.new(for: "")
        self.topThree = topThree
        self.upcomingTasks = upcomingTasks
        self.unreadCount = unreadCount
        if let username { self.username = username }
    }

    // MARK: Derived values for the UI

    /// Shows 0 if the student missed yesterday, even if the saved streak is still higher.
    var currentStreak: Int {
        guard let last = progress.streak.lastActiveDate else { return 0 }
        let cal = Calendar.current
        let gap = cal.dateComponents([.day], from: cal.startOfDay(for: last), to: cal.startOfDay(for: .now)).day ?? 0
        return gap <= 1 ? progress.streak.current : 0
    }

    /// Bar fill: total XP out of the next level's target (matches the "1,300 / 2,000 XP" text).
    var xpBarProgress: Double {
        let target = progress.xp.xpForNextLevel
        guard target > 0 else { return 0 }
        return min(max(Double(progress.xp.totalXP) / Double(target), 0), 1)
    }

    // MARK: Listening

    func startListening() {
        guard !isPreview, authHandle == nil else { return }
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.removeDataListeners()
                if let user { self.attach(user) } else { self.resetToSignedOut() }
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

    private func resetToSignedOut() {
        progress = ProgressModel.new(for: "")
        topThree = []; upcomingTasks = []; unreadCount = 0
        username = "Student"
    }

    private func attach(_ user: User) {
        let uid = user.uid
        let userRef = db.collection("users").document(uid)

        // Name: Firestore profile first, then the Auth display name.
        if let name = user.displayName, !name.isEmpty { username = name }
        userRef.getDocument { [weak self] snapshot, _ in
            let data = snapshot?.data() ?? [:]
            let name = (data["name"] ?? data["fullName"] ?? data["displayName"]) as? String
            guard let name, !name.isEmpty else { return }
            Task { @MainActor [weak self] in self?.username = name }
        }

        // XP, level, streak, coins
        let progressRef = userRef.collection("progress").document("summary")
        listeners.append(progressRef.addSnapshotListener { [weak self] snapshot, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if error != nil {
                    self.feedback = .error("Couldn't load your progress", "Check your connection and try again.")
                    return
                }
                guard let snapshot else { return }
                if snapshot.exists {
                    do { self.progress = try snapshot.data(as: ProgressModel.self) }
                    catch { self.feedback = .error("Couldn't read your progress", "Some of your data looks out of date.") }
                } else {
                    // First launch: create the starting document.
                    do { try progressRef.setData(from: ProgressModel.new(for: uid)) }
                    catch { self.feedback = .error("Couldn't set up your progress", "Please try again later.") }
                }
            }
        })

        // Leaderboard top 3
        listeners.append(db.collection("leaderboard")
            .order(by: "xp", descending: true).limit(to: 3)
            .addSnapshotListener { [weak self] snapshot, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if error != nil {
                        self.feedback = .error("Couldn't load the leaderboard", "Check your connection and try again.")
                        return
                    }
                    self.topThree = snapshot?.documents.compactMap { try? $0.data(as: LeaderboardEntry.self) } ?? []
                }
            })

        // Upcoming tasks: today onwards, soonest first. Finished ones are filtered here
        // (filtering in the query would need an extra Firestore index).
        let startOfToday = Calendar.current.startOfDay(for: .now)
        listeners.append(userRef.collection("studyTasks")
            .whereField("date", isGreaterThanOrEqualTo: Timestamp(date: startOfToday))
            .order(by: "date")
            .limit(to: 20)
            .addSnapshotListener { [weak self] snapshot, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if error != nil { return }          // the empty state is shown; no banner for this one
                    let tasks = snapshot?.documents.compactMap { try? $0.data(as: StudyTask.self) } ?? []
                    self.upcomingTasks = Array(
                        tasks.filter { !$0.isDone }
                            .sorted { ($0.date, $0.order) < ($1.date, $1.order) }
                            .prefix(5)
                    )
                }
            })

        // Ask for notification permission once, if any reminder is switched on.
        Task {
            guard NotificationSettings.load().anyEnabled else { return }
            if await NotificationService.shared.requestAuthorizationIfNeeded() {
                await NotificationService.shared.refreshReminders()
            }
        }

        // Unread count for the bell badge (a new notification may be a new quiz)
        listeners.append(userRef.collection("notifications")
            .whereField("isRead", isEqualTo: false)
            .addSnapshotListener { [weak self] snapshot, _ in
                Task { @MainActor [weak self] in
                    self?.unreadCount = snapshot?.documents.filter {
                        AppNotification.isDue(($0.data()["createdAt"] as? Timestamp)?.dateValue() ?? .distantPast)
                    }.count ?? 0
                    await NotificationService.shared.refreshReminders()
                }
            })
    }
}
