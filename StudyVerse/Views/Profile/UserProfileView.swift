//
//  UserProfileView.swift
//  StudyVerse
//
//  Branch: User-Profile-View
//  Owner: Maira Zaman
//
//  Another user's profile (read only): back button, "Profile", their avatar
//  (active look), @username, "Student · <institution>" (or Tutor), a stats
//  row (Level, Total XP, Streak), Badges, Courses and a Message button.
//  Opened from the chat (Contact Info "View Profile", tapping an avatar) and
//  from leaderboard rows:
//
//      UserProfileView(userId: uid)
//
//  Message finds or creates the 1-to-1 chat with Malak's
//  ChatService.findOrCreateDirectChat and pushes her DirectMessageView(chat:)
//  (so it must be shown inside a NavigationStack). Pass `onMessage` to do
//  something else instead. On your own profile it shows "This is you" and no
//  Message button.
//  The email is never loaded into the app or shown (see PublicProfileService).
//

import SwiftUI

struct UserProfileView: View {
    /// Optional override for Message (gets the userId). When nil, Message
    /// opens the chat itself.
    var onMessage: ((String) -> Void)?

    @State private var viewModel: UserProfileViewModel
    @ScaledMetric(relativeTo: .largeTitle) private var avatarSize: CGFloat = 132
    @Environment(\.dismiss) private var dismiss

    init(userId: String, onMessage: ((String) -> Void)? = nil) {
        self.onMessage = onMessage
        _viewModel = State(initialValue: UserProfileViewModel(userId: userId))
    }

    /// For SwiftUI previews and local testing (no Firestore).
    init(preview: PublicProfile? = nil,
         state: UserProfileViewModel.State? = nil,
         isCurrentUser: Bool = false,
         courses: [CourseSummary] = [],
         onMessage: ((String) -> Void)? = nil) {
        let userId = preview?.id ?? "preview-user"
        self.onMessage = onMessage
        _viewModel = State(initialValue: UserProfileViewModel(
            userId: userId, preview: preview, previewState: state,
            previewCurrentUserID: isCurrentUser ? userId : nil, previewCourses: courses))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Profile", showsBack: true, onBack: { dismiss() })

            switch viewModel.state {
            case .loading:
                Spacer()
                ProgressView("Loading profile…")
                    .tint(AppTheme.primary)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()

            case .notFound:
                ProfileMessageState(icon: "person.crop.circle.badge.questionmark",
                                    iconColor: AppTheme.textSecondary,
                                    title: "User not found",
                                    message: PublicProfileError.notFound.errorDescription ?? "")

            case .failed(let message):
                ProfileMessageState(icon: "wifi.exclamationmark",
                                    iconColor: AppTheme.error,
                                    title: "Couldn't load this profile",
                                    message: message) {
                    Task { await viewModel.load() }
                }

            case .loaded(let profile):
                ScrollView {
                    VStack(spacing: AppTheme.spacing) {
                        identity(profile)
                        StatsRow(profile: profile)
                        BadgesSection(badges: viewModel.badges(for: profile))
                        CoursesSection(courses: viewModel.courses)
                        if profile.role == .student, let pet = profile.pet {
                            PetSection(pet: pet)
                        }
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.vertical, AppTheme.spacing)
                }
                .scrollIndicators(.hidden)
                .refreshable { await viewModel.load() }

                if !viewModel.isCurrentUser {
                    MessageButton(isLoading: viewModel.isOpeningChat) { message() }
                        .accessibilityHint("Opens a chat with @\(profile.username)")
                        .padding(.horizontal, AppTheme.screenPadding)
                        .padding(.top, 8)
                        .padding(.bottom, AppTheme.spacing)
                }
            }
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task { if viewModel.profile == nil { await viewModel.load() } }
        .navigationDestination(isPresented: chatIsOpen) {
            if let chat = viewModel.openedChat {
                DirectMessageView(chat: chat)                   // Malak's screen
            }
        }
    }

    private func message() {
        if let onMessage {
            onMessage(viewModel.userId)
        } else {
            Task { await viewModel.openChat() }
        }
    }

    private var chatIsOpen: Binding<Bool> {
        Binding(get: { viewModel.openedChat != nil },
                set: { if !$0 { viewModel.openedChat = nil } })
    }

    // MARK: Avatar, @username, role

    private func identity(_ profile: PublicProfile) -> some View {
        VStack(spacing: 6) {
            UserAvatarView(name: profile.username, avatar: profile.avatar, size: avatarSize)
                .overlay { Circle().strokeBorder(AppTheme.surface, lineWidth: 4) }
                .shadow(color: AppTheme.primary.opacity(0.15), radius: 12, y: 6)
                .accessibilityLabel("@\(profile.username)'s avatar")
                .padding(.bottom, 4)

            Text("@\(profile.username)")
                .font(.title2.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)

            Text(profile.roleLine)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)

            if viewModel.isCurrentUser {
                Label("This is you", systemImage: "person.fill.checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(AppTheme.chipYellow, in: Capsule())
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

// MARK: - Stats

private struct StatsRow: View {
    let profile: PublicProfile

    var body: some View {
        HStack(spacing: 0) {
            stat(value: "\(profile.level)", label: "Level", icon: "rosette", color: AppTheme.primary)
            divider
            stat(value: profile.totalXP.formatted(), label: "Total XP", icon: "bolt.fill", color: AppTheme.accent)
            divider
            stat(value: "\(profile.streakDays)", label: "Day streak", icon: "flame.fill", color: AppTheme.streak)
        }
        .padding(.vertical, 14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }

    private func stat(value: String, label: String, icon: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(color)
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }

    private var divider: some View {
        Rectangle()
            .fill(AppTheme.primary.opacity(0.12))
            .frame(width: 1, height: 44)
    }
}

// MARK: - Badges

private struct BadgesSection: View {
    let badges: [(badge: ProfileBadge, isEarned: Bool)]

    var body: some View {
        ProfileSection(title: "Badges",
                       trailing: "\(badges.filter(\.isEarned).count)/\(badges.count)") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 10)], spacing: 12) {
                ForEach(badges, id: \.badge) { item in
                    BadgeTile(badge: item.badge, isEarned: item.isEarned)
                }
            }
        }
    }
}

private struct BadgeTile: View {
    let badge: ProfileBadge
    let isEarned: Bool

    private var color: Color {
        switch badge {
        case .onFire:    return AppTheme.streak
        case .quizStar:  return AppTheme.coin
        case .bookworm:  return AppTheme.accent
        case .topScorer: return AppTheme.primary
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: badge.icon)
                .font(.title2)
                .foregroundStyle(isEarned ? color : Color.gray)
                .frame(width: 56, height: 56)
                .background(isEarned ? AppTheme.surface.opacity(0.85) : Color.gray.opacity(0.12), in: Circle())
                .overlay { Circle().strokeBorder(isEarned ? color.opacity(0.35) : Color.gray.opacity(0.3), lineWidth: 1.5) }
                .overlay(alignment: .bottomTrailing) {
                    if !isEarned {
                        Image(systemName: "lock.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 20, height: 20)
                            .background(Color.gray, in: Circle())
                    }
                }
            Text(badge.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isEarned ? AppTheme.textPrimary : AppTheme.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isEarned ? "\(badge.title), earned" : "\(badge.title), locked. Needs \(badge.requirement)")
    }
}

// MARK: - Courses

/// The courses a user is in. TODO(Danah): pass her course data (mapped to
/// CourseSummary) once her course model is in the repo.
struct CoursesSection: View {
    let courses: [CourseSummary]

    var body: some View {
        ProfileSection(title: "Courses", trailing: courses.isEmpty ? nil : "\(courses.count)") {
            if courses.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "books.vertical")
                        .foregroundStyle(AppTheme.textSecondary)
                    Text("No courses yet")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 4)
            } else {
                VStack(spacing: 8) {
                    ForEach(courses) { course in
                        HStack(spacing: 12) {
                            Text(course.code)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppTheme.primary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AppTheme.cardInner, in: Capsule())
                            Text(course.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .lineLimit(2)
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: AppTheme.minTapSize)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

// MARK: - Message button

/// Big purple button with a chat bubble, like PrimaryButton (same size and
/// radius); shows a spinner while the chat is being opened.
private struct MessageButton: View {
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Label("Message", systemImage: "bubble.left.fill")
                    .font(.headline)
                    .opacity(isLoading ? 0 : 1)
                if isLoading { ProgressView().tint(.white) }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: AppTheme.buttonHeight)
            .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: AppTheme.buttonRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.buttonRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .accessibilityLabel(isLoading ? "Message, opening chat" : "Message")
    }
}

// MARK: - Shared pieces

private struct ProfileSection<Content: View>: View {
    let title: String
    var trailing: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let trailing {
                    Text(trailing)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            content()
        }
        .padding(AppTheme.spacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }
}

/// "User not found" and the network error (with Try Again).
private struct ProfileMessageState: View {
    let icon: String
    let iconColor: Color
    let title: String
    let message: String
    var onRetry: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: AppTheme.spacing) {
            Spacer()
            Image(systemName: icon)
                .font(.largeTitle)
                .foregroundStyle(iconColor)
            Text(title)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
            if let onRetry {
                PrimaryButton(title: "Try Again", action: onRetry)
                    .padding(.top, 8)
            }
            Spacer()
        }
        .padding(.horizontal, AppTheme.screenPadding)
    }
}

/// The user's pet, under their courses.
private struct PetSection: View {
    let pet: PetConfig

    var body: some View {
        HStack(spacing: AppTheme.spacing) {
            PetView(pet: pet, size: 64)
            VStack(alignment: .leading, spacing: 2) {
                Text("Pet")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Text(pet.name)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
            }
            Spacer()
        }
        .padding(AppTheme.spacing)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }
}

// MARK: - Previews

extension CourseSummary {
    static let previewList = [
        CourseSummary(id: "c1", code: "IT6008", name: "Mobile App Development"),
        CourseSummary(id: "c2", code: "IT7203", name: "Database Systems"),
    ]
}

#Preview("Student") {
    NavigationStack { UserProfileView(preview: .preview, courses: CourseSummary.previewList) }
}

#Preview("Tutor, no badges") {
    NavigationStack { UserProfileView(preview: .previewTutor) }
}

#Preview("This is you") {
    NavigationStack { UserProfileView(preview: .preview, isCurrentUser: true) }
}

#Preview("No avatar yet") {
    NavigationStack { UserProfileView(preview: .previewNoAvatar) }
}

#Preview("Not found") {
    NavigationStack { UserProfileView(state: .notFound) }
}

#Preview("Network error") {
    NavigationStack {
        UserProfileView(state: .failed(AuthError.network.errorDescription ?? ""))
    }
}

#Preview("Loading") {
    NavigationStack { UserProfileView(state: .loading) }
}
