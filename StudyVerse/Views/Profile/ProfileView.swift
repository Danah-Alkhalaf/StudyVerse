//
//  ProfileView.swift
//  StudyVerse
//
//  Branch: Profile-View
//  Owner: Maira Zaman
//
//  Avatar (UserAvatarView, initials until one is saved), full name,
//  @username, "Edit avatar" (AvatarCustomizationView), and rows: Progress (Fatima's
//  ProgressTrackingView), Shop ("New" chip), Account, Settings, Report an
//  Issue. "Log out" asks "Log out?" first, then calls onLoggedOut so the
//  app shows WelcomeView again.
//
//  Must be shown inside a NavigationStack (the rows push screens onto it).
//

import SwiftUI
import Combine

enum ProfileRoute: Hashable {
    case editAvatar
    case progress
    case pet
    case shop
    case account
    case settings
    case reportIssue
}

struct ProfileView: View {
    var showsBack: Bool = false
    var onLoggedOut: () -> Void = {}
    /// After a password change the user is logged out; the app should show
    /// WelcomeView(startAt: [.login(passwordJustUpdated: true)]).
    var onPasswordChanged: () -> Void = {}

    @State private var viewModel: ProfileViewModel
    @State private var confirmsLogOut = false
    @ScaledMetric(relativeTo: .largeTitle) private var avatarSize: CGFloat = 104
    @Environment(\.dismiss) private var dismiss

    init(showsBack: Bool = false,
         previewUser: UserModel? = nil,
         onLoggedOut: @escaping () -> Void = {},
         onPasswordChanged: @escaping () -> Void = {}) {
        self.showsBack = showsBack
        self.onLoggedOut = onLoggedOut
        self.onPasswordChanged = onPasswordChanged
        _viewModel = State(initialValue: ProfileViewModel(previewUser: previewUser))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Profile", showsBack: showsBack, onBack: { dismiss() })

            switch viewModel.state {
            case .loading:
                Spacer()
                ProgressView("Loading your profile…")
                    .tint(AppTheme.primary)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()

            case .failed(let message):
                ProfileErrorState(message: message) {
                    Task { await viewModel.load() }
                }

            case .loaded(let user):
                ScrollView {
                    VStack(spacing: AppTheme.spacing) {
                        identity(user)
                        rows
                        SecondaryButton(title: "Log out", isOutline: true) {
                            confirmsLogOut = true
                        }
                        .padding(.top, 8)
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.vertical, AppTheme.spacing)
                }
                .refreshable { await viewModel.load() }
            }
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task { if viewModel.user == nil { await viewModel.load() } }
        .alert("Log out?", isPresented: $confirmsLogOut) {
            Button("Cancel", role: .cancel) {}
            Button("Log out", role: .destructive) {
                if viewModel.logOut() { onLoggedOut() }
            }
        } message: {
            Text("You'll need to log in again to use StudyVerse.")
        }
        .hidesFloatingTabBar()          // no navbar on Profile or any screen opened from it
        .navigationDestination(for: ProfileRoute.self) { route in
            destination(for: route)
                .navigationBarBackButtonHidden(true)
                .toolbar(.hidden, for: .navigationBar)
                .hidesFloatingTabBar()
        }
    }

    // MARK: Avatar, name, username

    private func identity(_ user: UserModel) -> some View {
        VStack(spacing: 8) {
            UserAvatarView(user: user, size: avatarSize)
                .overlay { Circle().strokeBorder(Color.white, lineWidth: 4) }
                .shadow(color: AppTheme.primary.opacity(0.15), radius: 12, y: 6)

            Text(user.fullName)
                .font(.title2.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)

            Text("@\(user.username)")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)

            NavigationLink(value: ProfileRoute.editAvatar) {
                Label("Edit avatar", systemImage: "paintbrush.pointed.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
                    .padding(.horizontal, 16)
                    .frame(minHeight: AppTheme.minTapSize)
                    .background(AppTheme.card, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    // MARK: Rows

    private var rows: some View {
        VStack(spacing: 0) {
            ProfileRow(route: .progress, title: "Progress", icon: "chart.line.uptrend.xyaxis")
            RowDivider()
            ProfileRow(route: .pet, title: "My Pet", icon: "pawprint.fill")
            RowDivider()
            ProfileRow(route: .shop, title: "Shop", icon: "bag.fill", showsNewChip: true)
            RowDivider()
            ProfileRow(route: .account, title: "Account", icon: "person.crop.circle")
            RowDivider()
            ProfileRow(route: .settings, title: "Settings", icon: "gearshape.fill")
            RowDivider()
            ProfileRow(route: .reportIssue, title: "Report an Issue", icon: "exclamationmark.bubble.fill")
        }
        .padding(.vertical, 4)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }

    @ViewBuilder
    private func destination(for route: ProfileRoute) -> some View {
        switch route {
        case .progress:
            ProgressTrackingView()                              // Fatima's screen
        case .editAvatar:
            AvatarCustomizationView(user: viewModel.user,
                                    onSaved: { viewModel.updateAvatar($0) },
                                    onPurchased: { viewModel.addOwnedItem($0) })
        case .pet:
            PetCustomizationView(user: viewModel.user,
                                 onSaved: { viewModel.updatePet($0) },
                                 onPurchased: { viewModel.addOwnedItem($0) })
        case .shop:
            ShopView(user: viewModel.user) { viewModel.addOwnedItem($0) }
        case .account:
            AccountManagementView(onPasswordChanged: onPasswordChanged)
        case .settings:
            SettingsView()
        case .reportIssue:
            ReportIssueView()
        }
    }
}

// MARK: - Pieces

private struct ProfileRow: View {
    let route: ProfileRoute
    let title: String
    let icon: String
    var showsNewChip = false

    var body: some View {
        NavigationLink(value: route) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 40, height: 40)
                    .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                if showsNewChip {
                    Text("New")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(AppTheme.chipYellow, in: Capsule())
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.horizontal, AppTheme.spacing)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showsNewChip ? "\(title), new" : title)
    }
}

private struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(AppTheme.primary.opacity(0.08))
            .frame(height: 1)
            .padding(.leading, AppTheme.spacing + 52)
    }
}

private struct ProfileErrorState: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: AppTheme.spacing) {
            Spacer()
            Image(systemName: "wifi.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(AppTheme.error)
            Text("Couldn't load your profile")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
            PrimaryButton(title: "Try Again", action: onRetry)
                .padding(.top, 8)
            Spacer()
        }
        .padding(.horizontal, AppTheme.screenPadding)
    }
}

// MARK: - Temporary placeholder

/// Shown for screens that are not built yet (Edit Avatar, Shop, ...).
struct ComingSoonScreen: View {
    let title: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: title, showsBack: true, onBack: { dismiss() })
            Spacer()
            Image(systemName: "hammer.fill")
                .font(.largeTitle)
                .foregroundStyle(AppTheme.primary.opacity(0.5))
            Text("Coming soon")
                .font(.headline)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.top, 8)
            Spacer()
        }
        .studyverseBackground()
    }
}

#Preview("No avatar yet") {
    NavigationStack {
        ProfileView(previewUser: .preview)
    }
}

#Preview("With avatar") {
    NavigationStack {
        ProfileView(previewUser: .previewWithAvatar)
    }
}
