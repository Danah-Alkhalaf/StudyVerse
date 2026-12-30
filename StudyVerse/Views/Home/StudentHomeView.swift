//
//  StudentHomeView.swift
//  StudyVerse
//
//  Branch: feature/student-home-ui
//  Owner: Fatima Hajeeh
//
//  Matches Figma: logo + bell (with unread badge), profile/XP card,
//  streak + coins tiles, leaderboard top 3, upcoming tasks
//  (horizontal cards, or the dashed "No tasks yet" empty state).
//

import SwiftUI

enum HomeRoute: Hashable {
    case leaderboard, progress, notifications, profile, shop
}

struct StudentHomeView: View {
    @StateObject private var viewModel: StudentHomeViewModel
    @Environment(\.dynamicTypeSize) private var typeSize
    var onOpenPlan: () -> Void = {}
    var onOpenChats: () -> Void = {}
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    init(viewModel: StudentHomeViewModel? = nil,
         onOpenPlan: @escaping () -> Void = {},
         onOpenChats: @escaping () -> Void = {},
         onLoggedOut: @escaping () -> Void = {},
         onPasswordChanged: @escaping () -> Void = {}) {
        _viewModel = StateObject(wrappedValue: viewModel ?? StudentHomeViewModel())
        self.onOpenPlan = onOpenPlan
        self.onOpenChats = onOpenChats
        self.onLoggedOut = onLoggedOut
        self.onPasswordChanged = onPasswordChanged
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    topBar
                    profileCard
                    statTiles
                    leaderboardSection
                    upcomingSection
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 88)                    // so the last item scrolls clear of the pet button
                .frame(maxWidth: 700)                    // readable width on iPad
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .background(alignment: .bottom) {
                HomeWave()
                    .fill(AppTheme.card.opacity(0.45))
                    .frame(height: 170)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            }
            .studyverseBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .leaderboard:    LeaderboardView()
                case .progress:       ProgressTrackingView()
                case .notifications:  NotificationsView(onOpenChat: onOpenChats)
                case .shop:           ShopView().hidesFloatingTabBar()   // Maira's Shop
                case .profile:        // Maira's Profile; Progress is a row inside it
                    ProfileView(showsBack: true, onLoggedOut: onLoggedOut, onPasswordChanged: onPasswordChanged)
                        .navigationBarBackButtonHidden(true)
                        .toolbar(.hidden, for: .navigationBar)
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
                if UIImage(named: "StudyverseLogo") != nil {       // add the logo to Assets.xcassets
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

            NavigationLink(value: HomeRoute.notifications) {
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
                                .background(Color(hex: "#FFF1A8"), in: Capsule())   // (estimated) badge yellow
                                .offset(x: 6, y: -6)
                        }
                    }
            }
            .accessibilityLabel("Notifications")
            .accessibilityValue(viewModel.unreadCount == 0 ? "No unread" : "\(viewModel.unreadCount) unread")
        }
    }

    // MARK: Welcome card

    private var profileCard: some View {
        NavigationLink(value: HomeRoute.profile) {
            HStack(spacing: 14) {
                SavedAvatarView(userID: AvatarCache.currentUserID, size: 66) {
                    Image(systemName: "person.fill")
                        .font(.largeTitle)
                        .foregroundStyle(AppTheme.primary)
                        .frame(width: 66, height: 66)
                        .background(AppTheme.surface.opacity(0.7), in: Circle())
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Welcome back! ✨").font(.subheadline)
                        Spacer()
                        Text("Level \(viewModel.progress.xp.level)")
                            .font(.caption.bold())
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 12).padding(.vertical, 5)
                            .background(AppTheme.surface.opacity(0.7), in: Capsule())
                            .fixedSize()
                    }
                    Text(viewModel.username)
                        .font(.title3.bold())
                        .lineLimit(1)
                    XPBar(progress: viewModel.xpBarProgress)
                        .padding(.top, 4)
                    Text("\(viewModel.progress.xp.totalXP) / \(viewModel.progress.xp.xpForNextLevel) XP")
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .foregroundStyle(AppTheme.textPrimary)
            }
            .cardStyle()
            .lifted()
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topLeading) { sparkLines }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(viewModel.username), level \(viewModel.progress.xp.level)")
        .accessibilityValue("\(viewModel.progress.xp.totalXP) of \(viewModel.progress.xp.xpForNextLevel) XP")
        .accessibilityHint("Opens your profile")
        .accessibilityAddTraits(.isButton)
    }

    /// The three little lines above the welcome card.
    private var sparkLines: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach([-30.0, 0, 30], id: \.self) { angle in
                Capsule()
                    .fill(AppTheme.textPrimary)
                    .frame(width: 2.5, height: 10)
                    .rotationEffect(.degrees(angle))
            }
        }
        .offset(x: 4, y: -12)
        .accessibilityHidden(true)
    }

    // MARK: Streak + coins

    private var statTiles: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            statTile(route: .progress, hint: "Opens your progress", emoji: "🔥", title: "Daily Streak",
                     value: "\(viewModel.currentStreak) \(viewModel.currentStreak == 1 ? "day" : "days")")
            statTile(route: .shop, hint: "Opens the shop", emoji: "🪙", title: "Coins",
                     value: viewModel.progress.coins.balance.formatted())
        }
    }

    /// Streak opens Progress, coins open the Shop.
    private func statTile(route: HomeRoute, hint: String, emoji: String, title: String, value: String) -> some View {
        NavigationLink(value: route) {
            HStack(spacing: 10) {
                Text(emoji).font(.largeTitle).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(value).font(.headline)
                    Text(title).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward").font(.caption)
            }
            .foregroundStyle(AppTheme.textPrimary)
            .cardStyle(padding: 12)
            .lifted()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(hint)
    }

    // MARK: Section title

    private func sectionTitle(_ title: String, icon: String, action: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).accessibilityHidden(true)
            Text(title).font(.headline)
            Spacer()
            Text(action).font(.subheadline)
            Image(systemName: "chevron.forward").font(.caption)
        }
        .foregroundStyle(AppTheme.textPrimary)
        .frame(minHeight: AppTheme.minTapSize)
        .contentShape(Rectangle())
    }

    // MARK: Leaderboard preview

    private var leaderboardSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            NavigationLink(value: HomeRoute.leaderboard) {
                sectionTitle("Leaderboard", icon: "trophy", action: "View all")
            }
            .buttonStyle(.plain)

            if viewModel.topThree.isEmpty {
                EmptyStateCard(systemImage: "trophy", title: "No rankings yet",
                               message: "Earn XP to appear on the leaderboard.")
            } else {
                VStack(spacing: 2) {
                    ForEach(Array(viewModel.topThree.enumerated()), id: \.element.id) { index, entry in
                        HStack(spacing: 10) {
                            Text("\(index + 1)").font(.subheadline.bold()).frame(width: 16)
                            Image(systemName: "crown.fill")
                                .font(.footnote)
                                .foregroundStyle(AppTheme.coin)
                                .opacity(index == 0 ? 1 : 0)
                                .accessibilityHidden(true)
                            SavedAvatarView(userID: entry.id, size: 40) { InitialsAvatar(name: entry.name) }
                            Text(entry.name).font(.subheadline).lineLimit(1)
                            Spacer()
                            Text("\(entry.xp.formatted()) XP").font(.subheadline.bold())
                        }
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(index == 0 ? AppTheme.cardInner : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
                .cardStyle(padding: 8)
                .lifted()
            }
        }
    }

    // MARK: Upcoming tasks

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: onOpenPlan) {
                sectionTitle("Upcoming Tasks", icon: "calendar", action: "View plan")
            }
            .buttonStyle(.plain)

            if viewModel.upcomingTasks.isEmpty {
                EmptyStateCard(systemImage: "calendar.badge.checkmark", title: "No tasks yet",
                               message: "Create a study plan to get daily tasks.") {
                    Button("Create Plan", action: onOpenPlan).buttonStyle(PrimaryButtonStyle())
                }
            } else {
                ForEach(viewModel.upcomingTasks.prefix(3)) { task in
                    UpcomingTaskCard(task: task, action: onOpenPlan)
                }
            }
        }
    }
}

// MARK: - Home decoration

private extension View {
    /// Soft white edge and shadow, only on the Home cards.
    func lifted() -> some View {
        overlay {
            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                .strokeBorder(AppTheme.surface.opacity(0.9), lineWidth: 1.5)
        }
        .shadow(color: AppTheme.primary.opacity(0.10), radius: 10, y: 4)
    }
}

private struct HomeWave: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.45))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.25),
                   control1: CGPoint(x: r.width * 0.3, y: r.minY),
                   control2: CGPoint(x: r.width * 0.65, y: r.minY + r.height * 0.8))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Task card

struct UpcomingTaskCard: View {
    let task: StudyTask
    var action: () -> Void = {}

    private var dayText: String {
        Calendar.current.isDateInToday(task.date) ? "Today"
        : Calendar.current.isDateInTomorrow(task.date) ? "Tomorrow"
        : task.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                VStack(spacing: 14) {
                    Image(systemName: task.kind.systemImage)
                    Image(systemName: "circle")
                }
                .font(.title2)
                .foregroundStyle(AppTheme.accent)

                VStack(alignment: .leading, spacing: 3) {
                    Text(dayText)
                        .font(.caption)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(AppTheme.cardInner, in: Capsule())
                        .padding(.bottom, 4)
                    Text(task.title).font(.headline)
                    Text(task.courseName ?? "\(task.kind.title) · \(task.minutes) min").font(.caption)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 22) {
                    Text("+\(task.xpReward) XP").font(.subheadline.bold()).foregroundStyle(AppTheme.accent)
                    Image(systemName: "chevron.forward").font(.footnote)
                }
            }
            .foregroundStyle(AppTheme.textPrimary)
            .cardStyle()
            .lifted()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens your study plan")
    }
}

#Preview("With tasks") {
    StudentHomeView(viewModel: StudentHomeViewModel(progress: .preview,
                                     topThree: Array(LeaderboardEntry.samples.prefix(3)),
                                     upcomingTasks: StudyTask.samples, unreadCount: 3, username: "Fatima"))
}

#Preview("No tasks yet") {
    StudentHomeView(viewModel: StudentHomeViewModel(progress: .preview,
                                     topThree: Array(LeaderboardEntry.samples.prefix(3)), unreadCount: 3, username: "Fatima"))
}
