//
//  ShopView.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  Shop (Profile -> Shop). Coin balance at the top, Avatar / Pet tabs, and a
//  grid of every paid item. Each item shows a preview on the user's own
//  avatar or pet and its price; owned items show "Owned". Tapping an item
//  opens BuyItemSheet; buying takes the coins and unlocks the item.
//
//  BuyItemSheet and PriceChip are also used by the avatar and pet editors.
//

import SwiftUI

struct ShopView: View {
    /// Called after something is bought, with the item id.
    var onPurchased: (String) -> Void = { _ in }

    @State private var viewModel: ShopViewModel
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric private var artSize: CGFloat = 72

    init(user: UserModel? = nil,
         previewCoins: Int? = nil,
         onPurchased: @escaping (String) -> Void = { _ in }) {
        self.onPurchased = onPurchased
        _viewModel = State(initialValue: ShopViewModel(user: user, previewCoins: previewCoins))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Shop", showsBack: true, onBack: { dismiss() }) {
                CoinBalanceChip(coins: viewModel.coins)
            }

            switch viewModel.state {
            case .loading:
                Spacer()
                ProgressView("Loading the Shop…")
                    .tint(AppTheme.primary)
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()

            case .failed(let message):
                Spacer()
                VStack(spacing: AppTheme.spacing) {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                        .multilineTextAlignment(.center)
                    PrimaryButton(title: "Try Again") { Task { await viewModel.load() } }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                Spacer()

            case .loaded:
                Text("Spend the coins you earn from quizzes on new looks for your avatar and pet.")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.bottom, 8)

                Picker("Category", selection: $viewModel.tab) {
                    ForEach(ShopViewModel.Tab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 8)

                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: artSize + 36), spacing: 12)], spacing: 12) {
                        ForEach(viewModel.items) { item in
                            ShopItemTile(item: item,
                                         avatar: viewModel.avatar,
                                         pet: viewModel.pet,
                                         artSize: artSize,
                                         isOwned: viewModel.isOwned(item)) {
                                viewModel.select(item)
                            }
                        }
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.vertical, 8)
                }
                .scrollIndicators(.hidden)
            }
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
        .sheet(item: $viewModel.itemToBuy) { item in
            BuyItemSheet(name: item.name,
                         price: item.price,
                         coins: viewModel.coins,
                         isBuying: viewModel.isBuying) {
                ShopItemArt(item: item, avatar: viewModel.avatar, pet: viewModel.pet, size: 96)
            } onBuy: {
                Task {
                    await viewModel.buy(item)
                    if viewModel.isOwned(item) { onPurchased(item.id) }
                }
            }
            .presentationDetents([.medium])
        }
    }
}

// MARK: - Pieces

/// The item shown on the user's own avatar or pet.
private struct ShopItemArt: View {
    let item: ShopItem
    let avatar: AvatarConfig
    let pet: PetConfig
    let size: CGFloat

    var body: some View {
        switch item.source {
        case .avatar(let option):
            UserAvatarView(name: "", avatar: avatar.applying(option), size: size)
                .overlay(alignment: .bottomLeading) {
                    if let hex = option.hex {
                        Circle()
                            .fill(Color(hex: hex))
                            .overlay { Circle().strokeBorder(Color.white, lineWidth: 2) }
                            .frame(width: size * 0.3, height: size * 0.3)
                    }
                }
        case .pet(let option):
            PetView(pet: pet.applying(option), size: size)
        }
    }
}

private struct ShopItemTile: View {
    let item: ShopItem
    let avatar: AvatarConfig
    let pet: PetConfig
    let artSize: CGFloat
    let isOwned: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ShopItemArt(item: item, avatar: avatar, pet: pet, size: artSize)
                Text(item.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if isOwned {
                    Label("Owned", systemImage: "checkmark")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppTheme.success)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                } else {
                    PriceChip(price: item.price)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isOwned ? "\(item.name), owned" : "\(item.name), \(item.price) coins")
    }
}

/// Small yellow chip with a coin and a price.
struct PriceChip: View {
    let price: Int

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "bitcoinsign.circle.fill")
                .foregroundStyle(AppTheme.coin)
            Text("\(price)")
                .foregroundStyle(AppTheme.textPrimary)
        }
        .font(.caption2.weight(.bold))
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(AppTheme.chipYellow, in: Capsule())
    }
}

/// "Buy X for N coins?" sheet, used by the Shop and the avatar / pet editors.
struct BuyItemSheet<Art: View>: View {
    let name: String
    let price: Int
    let coins: Int?
    let isBuying: Bool
    @ViewBuilder var art: () -> Art
    let onBuy: () -> Void

    @Environment(\.dismiss) private var dismiss

    private var canAfford: Bool { (coins ?? 0) >= price }

    var body: some View {
        VStack(spacing: AppTheme.spacing) {
            art()
                .padding(.top, 8)
            Text("Buy \(name)?")
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
            HStack(spacing: 4) {
                Image(systemName: "bitcoinsign.circle.fill")
                    .foregroundStyle(AppTheme.coin)
                Text("\(price) coins")
                    .foregroundStyle(AppTheme.textPrimary)
            }
            .font(.headline)

            if let coins {
                Text(canAfford ? "You have \(coins) coins. You'll have \(coins - price) left."
                               : "You have \(coins) coins. Earn \(price - coins) more by doing quizzes.")
                    .font(.subheadline)
                    .foregroundStyle(canAfford ? AppTheme.textSecondary : AppTheme.error)
                    .multilineTextAlignment(.center)
            }

            PrimaryButton(title: "Buy for \(price) coins", isLoading: isBuying, action: onBuy)
                .disabled(!canAfford)
            SecondaryButton(title: "Not now") { dismiss() }
        }
        .padding(AppTheme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .studyverseBackground()
    }
}

#Preview {
    NavigationStack {
        ShopView(user: .previewWithAvatar, previewCoins: 320)
    }
}
