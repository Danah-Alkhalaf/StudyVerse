//
//  TutorHomeView.swift
//  StudyVerse
//
//  Branch: feature/tutor-home
//  Owner: Fatima Hajeeh
//
//  Matches Figma "Tutor Home": logo + bell (unread badge), profile card with the
//  Tutor badge, and "My Students Leaderboard" (top 5, with a View all link).
//

import SwiftUI

enum TutorRoute: Hashable {
    case leaderboard, notifications, profile
}

struct TutorHomeView: View {
    @StateObject private var viewModel: TutorHomeViewModel
    var onOpenChats: (() -> Void)?
    /// The signed-in tutor: shows their avatar and opens their profile.
    var user: UserModel?
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    init(viewModel: TutorHomeViewModel? = nil, onOpenChats: (() -> Void)? = nil,
         user: UserModel? = nil,
         onLoggedOut: @escaping () -> Void = {},
         onPasswordChanged: @escaping () -> Void = {}) {
        _viewModel = StateObject(wrappedValue: viewModel ?? TutorHomeViewModel())
        self.onOpenChats = onOpenChats
        self.user = user
        self.onLoggedOut = onLoggedOut
        self.onPasswordChanged = onPasswordChanged
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    topBar
                    profileCard
                    leaderboardSection
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.top, 25)                       // + safe area ≈ 84pt
                .padding(.bottom, 88)                    // so the last item scrolls clear of the pet button
                .frame(maxWidth: 700)                    // readable width on iPad
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .refreshable { viewModel.loadLeaderboard() }
            .studyverseBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: TutorRoute.self) { route in
                switch route {
                case .leaderboard:    TutorLeaderboardView()
                case .notifications:  TutorNotificationsView(onOpenChat: onOpenChats)
                case .profile:
                    // Profile: avatar editing, settings and log out (same screen students use)
                    ProfileView(showsBack: true, onLoggedOut: onLoggedOut, onPasswordChanged: onPasswordChanged)
                }
            }
        }
        .feedbackBanner($viewModel.feedback)
        .onAppear { viewModel.startListening() }
        .onDisappear { viewModel.stopListening() }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 12) {
            Group {
                if UIImage(named: "StudyverseLogo") != nil {            // add the logo to Assets.xcassets
                    Image("StudyverseLogo").resizable().scaledToFit()
                } else {
                    Image(systemName: "graduationcap.fill").font(.title2).foregroundStyle(AppTheme.primary)
                }
            }
            .frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)

            Text("Studyverse")
                .font(.title2.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            NavigationLink(value: TutorRoute.notifications) {
                Image(systemName: "bell")
                    .font(.title3)
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 48, height: 48)
                    .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        if viewModel.unreadCount > 0 {
                            Text(viewModel.unreadCount > 99 ? "99+" : "\(viewModel.unreadCount)")
                                .font(.caption2.bold())
                                .foregroundStyle(AppTheme.primary)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color(hex: "#FFF1A8"), in: Capsule())     // (estimated) badge yellow
                                .offset(x: 6, y: -6)
                        }
                    }
            }
            .accessibilityLabel("Notifications")
            .accessibilityValue(viewModel.unreadCount == 0 ? "No unread" : "\(viewModel.unreadCount) unread")
        }
    }

    // MARK: Profile

    private var profileCard: some View {
        NavigationLink(value: TutorRoute.profile) {
        HStack(spacing: 14) {
            Group {
                if let user {
                    UserAvatarView(user: user, size: 56)
                } else {
                    Text(String(viewModel.username.prefix(1)).uppercased())
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(AppTheme.primary)
                        .frame(width: 56, height: 56)
                        .background(AppTheme.avatarFill, in: Circle())
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(viewModel.username)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text("Tutor")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 3)
                    .background(AppTheme.primary, in: Capsule())
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
        }
        .cardStyle()
        .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(viewModel.username), tutor")
        .accessibilityHint("Opens your profile, avatar and settings")
    }

    // MARK: Students leaderboard

    private var leaderboardSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("My Students Leaderboard")
                    .font(.title3.bold())
                    .foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                NavigationLink(value: TutorRoute.leaderboard) {
                    HStack(spacing: 4) {
                        Text("View all")
                        Image(systemName: "chevron.forward")
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.primary)
                    .frame(minHeight: AppTheme.minTapSize)
                }
            }

            if viewModel.isLoading && viewModel.topStudents.isEmpty {
                ProgressView("Loading students…")
                    .tint(AppTheme.primary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if viewModel.topStudents.isEmpty {
                EmptyStateCard(systemImage: "person.2", title: "No students yet",
                               message: "Students appear here once they start earning XP.")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(viewModel.topStudents.enumerated()), id: \.element.id) { index, student in
                        StudentRankRow(rank: index + 1, student: student)
                        if index < viewModel.topStudents.count - 1 { Divider().overlay(AppTheme.surface.opacity(0.7)) }
                    }
                }
                .cardStyle(padding: 14)
            }
        }
    }
}

// MARK: - One student row (used on Tutor Home and the Students Leaderboard)

struct StudentRankRow: View {
    let rank: Int
    let student: StudentRank
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.footnote.bold())
                .foregroundStyle(rank == 1 ? Color.white : AppTheme.textPrimary)
                .frame(width: 28, height: 28)
                .background {
                    if rank == 1 { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(AppTheme.primary) }
                }

            SavedAvatarView(userID: student.id, size: 40) {
                Text(String(student.name.prefix(1)).uppercased())
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(AppTheme.avatarFill, in: Circle())
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(student.name).font(.subheadline.weight(.semibold)).lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                Text(student.detailText).font(.caption).foregroundStyle(AppTheme.textSecondary).lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            }
            Spacer(minLength: 8)
            Text("\(student.xp.formatted()) XP").font(.subheadline.bold()).fixedSize()
        }
        .foregroundStyle(AppTheme.textPrimary)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Rank \(rank), \(student.name), \(student.detailText), \(student.xp) XP")
    }
}

#Preview("With students") {
    TutorHomeView(viewModel: TutorHomeViewModel(previewStudents: Array(StudentRank.samples.prefix(5)),
                                                unreadCount: 2, username: "Mr. Ahmed"))
}

#Preview("No students yet") {
    TutorHomeView(viewModel: TutorHomeViewModel(previewStudents: [], username: "Mr. Ahmed"))
}
