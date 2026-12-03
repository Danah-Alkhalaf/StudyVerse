//
//  UserProfileViewModel.swift
//  StudyVerse
//
//  Branch: User-Profile-View
//  Owner: Maira Zaman
//
//  Loads another user's public profile for UserProfileView.
//  States: loading -> loaded(profile), notFound, or failed(message) (network
//  error; also shown as a FeedbackBanner). If the profile is the logged-in
//  user's own, the screen shows "This is you" and no Message button.
//  Message opens the 1-to-1 chat through Malak's ChatService (her code is
//  only called, not changed).
//  Badges are calculated from the progress summary (no extra collection);
//  every threshold is in ProfileBadge.Threshold.
//

import Foundation
import Observation

// MARK: - Badges

enum ProfileBadge: String, CaseIterable, Identifiable {
    case onFire, quizStar, bookworm, topScorer

    /// The only place the badge rules live.
    enum Threshold {
        static let streakDays = 7            // On Fire
        static let quizzesCompleted = 10     // Quiz Star
        static let studyMinutes = 600        // Bookworm (10 hours)
        static let perfectScores = 3         // Top Scorer
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .onFire:    return "On Fire"
        case .quizStar:  return "Quiz Star"
        case .bookworm:  return "Bookworm"
        case .topScorer: return "Top Scorer"
        }
    }

    var icon: String {
        switch self {
        case .onFire:    return "flame"
        case .quizStar:  return "star"
        case .bookworm:  return "book"
        case .topScorer: return "trophy"
        }
    }

    /// What it takes, e.g. "7-day streak".
    var requirement: String {
        switch self {
        case .onFire:    return "\(Threshold.streakDays)-day streak"
        case .quizStar:  return "\(Threshold.quizzesCompleted) quizzes completed"
        case .bookworm:  return "\(Threshold.studyMinutes / 60) hours of study"
        case .topScorer: return "\(Threshold.perfectScores) perfect scores"
        }
    }

    func isEarned(by profile: PublicProfile) -> Bool {
        switch self {
        case .onFire:    return profile.streakDays >= Threshold.streakDays
        case .quizStar:  return profile.stats.quizzesCompleted >= Threshold.quizzesCompleted
        case .bookworm:  return profile.stats.totalStudyMinutes >= Threshold.studyMinutes
        case .topScorer: return profile.stats.perfectScores >= Threshold.perfectScores
        }
    }
}

// MARK: - Courses

/// One course on a profile. Placeholder shape until Danah's course model is
/// in the repo (then map her model to this, or replace it).
struct CourseSummary: Identifiable, Equatable {
    let id: String
    var code: String       // e.g. "IT6008"
    var name: String       // e.g. "Mobile App Development"
}

// MARK: - View model

@MainActor
@Observable
final class UserProfileViewModel {
    enum State: Equatable {
        case loading
        case loaded(PublicProfile)
        case notFound
        case failed(String)
    }

    let userId: String
    var state: State = .loading
    var banner: FeedbackMessage?
    /// TODO(Danah): fill from her course model (the courses this user is in)
    /// once it is in the repo. Until then profiles show "No courses yet".
    var courses: [CourseSummary] = []
    /// Message: true while Malak's ChatService finds / creates the chat.
    var isOpeningChat = false
    /// Set when the chat is ready; the view pushes DirectMessageView(chat:).
    var openedChat: ChatModel?

    private let isPreview: Bool
    private let currentUserID: String?
    private let service: PublicProfileService?

    /// Pass `preview` (and optionally `previewState` / `previewCurrentUserID`)
    /// for SwiftUI previews; leave them nil for real data.
    init(userId: String,
         preview: PublicProfile? = nil,
         previewState: State? = nil,
         previewCurrentUserID: String? = nil,
         previewCourses: [CourseSummary] = [],
         service: PublicProfileService? = nil,
         auth: AuthenticationService? = nil) {
        self.userId = userId
        self.isPreview = preview != nil || previewState != nil
        self.service = isPreview ? nil : (service ?? .shared)
        self.currentUserID = isPreview ? previewCurrentUserID : (auth ?? .shared).currentUID
        self.courses = previewCourses
        if let previewState { state = previewState }
        else if let preview { state = .loaded(preview) }
    }

    var profile: PublicProfile? {
        if case .loaded(let profile) = state { return profile }
        return nil
    }

    /// The logged-in user is looking at their own profile.
    var isCurrentUser: Bool { currentUserID == userId }

    func badges(for profile: PublicProfile) -> [(badge: ProfileBadge, isEarned: Bool)] {
        ProfileBadge.allCases.map { ($0, $0.isEarned(by: profile)) }
    }

    /// Finds or creates the 1-to-1 chat with this user (Malak's ChatService),
    /// then the view pushes her DirectMessageView.
    func openChat() async {
        guard !isCurrentUser, !isOpeningChat else { return }
        isOpeningChat = true
        defer { isOpeningChat = false }
        do {
            openedChat = try await ChatService.shared.findOrCreateDirectChat(between: CurrentUser.id, and: userId)
        } catch {
            banner = .error("Couldn't open the chat. Try again.")
        }
    }

    func load() async {
        guard !isPreview, let service else { return }
        if profile == nil { state = .loading }
        do {
            state = .loaded(try await service.fetchProfile(userId: userId))
        } catch PublicProfileError.notFound {
            state = .notFound
        } catch {
            let message = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't load this profile. Please try again."
            banner = .error("Couldn't load this profile", message)
            // Keep showing old data if we had it.
            if profile == nil { state = .failed(message) }
        }
    }
}
