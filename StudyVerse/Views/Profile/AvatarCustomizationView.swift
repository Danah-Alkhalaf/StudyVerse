//
//  AvatarCustomizationView.swift
//  StudyVerse
//
//  Branch: Avatar-Customization
//  Owner: Maira Zaman
//
//  "Edit Avatar" (opened from ProfileView).
//  - No saved avatar yet: a gender step first (Female / Male tiles with the
//    default look of each + Continue). Saved avatar: straight to the tabs,
//    with a small "Change" link for gender under the preview.
//  - Live preview pinned at the top (never scrolls away), coin balance in
//    the header.
//  - Tab bar: Skin, Hair, Color, Face, Outfit, Jacket, Accessory (+ Beard
//    for male).
//  - Each tab shows option tiles with a mini preview of the avatar wearing
//    that option, a check on the selected one, and lock + price on locked
//    ones (tapping a locked one opens "Shop coming soon").
//  - Save at the bottom shows a FeedbackBanner.
//
//  Art: "Avataaars" by Pablo Stanley (https://avataaars.com/), free for
//  personal and commercial use.
//

import SwiftUI

struct AvatarCustomizationView: View {
    /// Called after a successful save, so the previous screen can update.
    var onSaved: (AvatarConfig) -> Void = { _ in }

    @State private var viewModel: AvatarCustomizationViewModel
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .largeTitle) private var previewSize: CGFloat = 176
    @ScaledMetric private var tileArtSize: CGFloat = 72
    @ScaledMetric(relativeTo: .largeTitle) private var genderArtSize: CGFloat = 132

    init(user: UserModel? = nil,
         previewCoins: Int? = nil,
         onSaved: @escaping (AvatarConfig) -> Void = { _ in }) {
        self.onSaved = onSaved
        _viewModel = State(initialValue: AvatarCustomizationViewModel(user: user, previewCoins: previewCoins))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Edit Avatar", showsBack: true, onBack: { dismiss() }) {
                CoinBalanceChip(coins: viewModel.coins)
            }

            switch viewModel.state {
            case .loading:
                Spacer()
                ProgressView("Loading your avatar…")
                    .tint(AppTheme.primary)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()

            case .failed(let message):
                errorState(message)

            case .loaded where viewModel.step == .gender:
                genderStep

            case .loaded:
                livePreview
                genderLink
                tabBar
                ScrollView {
                    tabContent
                        .padding(.horizontal, AppTheme.screenPadding)
                        .padding(.vertical, AppTheme.spacing)
                }
                .scrollIndicators(.hidden)
                saveButton
            }
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
        .sheet(item: $viewModel.lockedItem) { item in
            ShopComingSoonSheet(item: item, coins: viewModel.coins)
                .presentationDetents([.medium])
        }
    }

    // MARK: Preview (pinned)

    private var livePreview: some View {
        VStack(spacing: 2) {
            UserAvatarView(name: viewModel.user?.fullName ?? "", avatar: viewModel.draft, size: previewSize)
                .overlay { Circle().strokeBorder(Color.white, lineWidth: 4) }
                .shadow(color: AppTheme.primary.opacity(0.15), radius: 12, y: 6)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Avatar preview: \(viewModel.draft.accessibilityDescription)")
            // Required credit for the Vecteezy face art (free license).
            Link("Avatar art: Vecteezy.com", destination: Self.vecteezyURL)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .accessibilityHint("Opens vecteezy.com")
        }
        .padding(.top, 4)
        .padding(.bottom, 2)
    }

    private static let vecteezyURL = URL(string: "https://www.vecteezy.com")!

    private var genderLink: some View {
        HStack(spacing: 4) {
            Text(viewModel.draft.selected(.body).name)
                .foregroundStyle(AppTheme.textSecondary)
            Text("·").foregroundStyle(AppTheme.textSecondary)
            Button("Change") { withAnimation { viewModel.changeGender() } }
                .foregroundStyle(AppTheme.primary)
                .accessibilityLabel("Change gender")
        }
        .font(.footnote.weight(.semibold))
        .frame(minHeight: AppTheme.minTapSize)
    }

    // MARK: Gender step

    private var genderStep: some View {
        VStack(spacing: AppTheme.spacing) {
            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    VStack(spacing: 6) {
                        Text("Choose your avatar")
                            .font(.title2.bold())
                            .foregroundStyle(AppTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text("You can change everything else on the next screen.")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 8)

                    HStack(spacing: AppTheme.spacing) {
                        ForEach([AvatarConfig.Body.female, .male], id: \.self) { body in
                            GenderTile(title: body == .female ? "Female" : "Male",
                                       look: viewModel.look(for: body),
                                       artSize: genderArtSize,
                                       isSelected: viewModel.pickedGender == body) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    viewModel.pickGender(body)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, AppTheme.spacing)
            }
            PrimaryButton(title: "Continue") {
                withAnimation(.easeInOut(duration: 0.25)) { viewModel.continueFromGender() }
            }
            .disabled(viewModel.pickedGender == nil)
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, AppTheme.spacing)
        }
    }

    // MARK: Tabs

    private var tabBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(viewModel.tabs) { tab in
                        let isSelected = viewModel.tab == tab
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { viewModel.tab = tab }
                        } label: {
                            Text(tab.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(isSelected ? Color.white : AppTheme.primary)
                                .padding(.horizontal, 16)
                                .frame(minHeight: AppTheme.minTapSize)
                                .background(isSelected ? AppTheme.primary : AppTheme.card, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .id(tab)
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
            }
            .scrollIndicators(.hidden)
            .onChange(of: viewModel.tab) { _, tab in
                withAnimation { proxy.scrollTo(tab, anchor: .center) }
            }
        }
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private var tabContent: some View {
        let sections = viewModel.sections(for: viewModel.tab)
        VStack(spacing: AppTheme.spacing) {
            ForEach(sections) { section in
                AvatarSection(title: section.title) {
                    if section.isGrid {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: tileArtSize + 20), spacing: 10)],
                                  spacing: 10) {
                            tiles(for: section.kind)
                        }
                    } else {
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 10) { tiles(for: section.kind) }
                                .padding(.vertical, 2)
                        }
                        .scrollIndicators(.hidden)
                    }
                }
            }
        }
        .id(viewModel.tab)          // fresh layout per tab
    }

    private func tiles(for kind: AvatarOption.Kind) -> some View {
        ForEach(viewModel.options(for: kind), id: \.shopItemID) { option in
            AvatarOptionTile(option: option,
                             preview: viewModel.preview(with: option),
                             artSize: tileArtSize,
                             isSelected: viewModel.isSelected(option),
                             isLocked: viewModel.isLocked(option)) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { viewModel.select(option) }
            }
        }
    }

    // MARK: Save

    private var saveButton: some View {
        PrimaryButton(title: "Save", isLoading: viewModel.isSaving) {
            Task {
                if let saved = await viewModel.save() { onSaved(saved) }
            }
        }
        .disabled(!viewModel.hasChanges)
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, AppTheme.spacing)
    }

    // MARK: Error

    private func errorState(_ message: String) -> some View {
        VStack(spacing: AppTheme.spacing) {
            Spacer()
            Image(systemName: "wifi.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(AppTheme.error)
            Text("Couldn't load your avatar")
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
            PrimaryButton(title: "Try Again") { Task { await viewModel.load() } }
                .padding(.top, 8)
            Spacer()
        }
        .padding(.horizontal, AppTheme.screenPadding)
    }
}

// MARK: - Pieces

/// Big Female / Male choice on the gender step.
private struct GenderTile: View {
    let title: String
    let look: AvatarConfig
    let artSize: CGFloat
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                UserAvatarView(name: title, avatar: look, size: artSize)
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, AppTheme.primary)
                        }
                    }
                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .padding(AppTheme.spacing)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.white : AppTheme.card,
                        in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                    .strokeBorder(isSelected ? AppTheme.primary : .clear, lineWidth: 2)
            }
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Yellow coin chip for the header. Shows a dash while loading.
struct CoinBalanceChip: View {
    let coins: Int?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "bitcoinsign.circle.fill")
                .foregroundStyle(AppTheme.coin)
            Text(coins.map(String.init) ?? "–")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .frame(minHeight: AppTheme.minTapSize)
        .background(AppTheme.chipYellow, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(coins.map { "\($0) coins" } ?? "Coins loading")
    }
}

private struct AvatarSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(AppTheme.spacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }
}

private struct AvatarOptionTile: View {
    let option: AvatarOption
    let preview: AvatarConfig
    let artSize: CGFloat
    let isSelected: Bool
    let isLocked: Bool
    let action: () -> Void

    private var isColor: Bool { option.hex != nil }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                UserAvatarView(name: "", avatar: preview, size: artSize)
                    .opacity(isLocked ? 0.55 : 1)
                    .overlay(alignment: .bottomLeading) {
                        if isColor {
                            Circle()
                                .fill(option.color)
                                .overlay { Circle().strokeBorder(Color.white, lineWidth: 2) }
                                .frame(width: artSize * 0.32, height: artSize * 0.32)
                        }
                    }
                    .overlay(alignment: .topTrailing) { badge }

                Text(option.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if isLocked {
                    HStack(spacing: 2) {
                        Image(systemName: "bitcoinsign.circle.fill")
                            .foregroundStyle(AppTheme.coin)
                        Text("\(option.price)")
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(AppTheme.chipYellow, in: Capsule())
                }
            }
            .padding(8)
            .frame(width: artSize + 20)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(isSelected ? Color.white : Color.white.opacity(0.5),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? AppTheme.primary : .clear, lineWidth: 2)
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLocked ? "\(option.name), locked, \(option.price) coins" : option.name)
        .accessibilityHint(isLocked ? "Opens the shop" : "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private var badge: some View {
        if isSelected {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, AppTheme.primary)
                .offset(x: 4, y: -4)
        } else if isLocked {
            Image(systemName: "lock.fill")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .padding(5)
                .background(AppTheme.primary, in: Circle())
                .offset(x: 4, y: -4)
        }
    }
}

/// Placeholder until ShopView exists.
private struct ShopComingSoonSheet: View {
    let item: AvatarOption
    let coins: Int?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: AppTheme.spacing) {
            Image(systemName: "bag.fill")
                .font(.largeTitle)
                .foregroundStyle(AppTheme.primary)
                .frame(width: 72, height: 72)
                .background(AppTheme.card, in: Circle())
                .accessibilityHidden(true)
            Text("Shop coming soon")
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)
            Text("\(item.name) costs \(item.price) coins. You'll be able to buy it in the Shop soon.")
                .font(.body)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
            if let coins {
                Text("You have \(coins) coins.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
            }
            PrimaryButton(title: "OK") { dismiss() }
                .padding(.top, 8)
        }
        .padding(AppTheme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .studyverseBackground()
    }
}

// MARK: - Previews

#Preview("Saved avatar") {
    NavigationStack {
        AvatarCustomizationView(user: .previewWithAvatar, previewCoins: 320)
    }
}

#Preview("New user") {
    NavigationStack {
        AvatarCustomizationView(user: .preview, previewCoins: 320)
    }
}
