//
//  ShopView.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  Shop (Profile -> Shop). A "Your coins" card at the top, Avatar / Pet pill
//  tabs, then one section per kind of item (Hairstyles, Hair colours, Pets,
//  Backgrounds, ...) as a horizontal row of cards. Each card shows the item on
//  the user's own avatar or pet (colour items add a colour dot), its
//  name and its price; owned items show "Owned ✓". Tapping an item opens
//  BuyItemSheet; buying takes the coins and unlocks the item.
//
//  BuyItemSheet and PriceChip are also used by the avatar and pet editors.
//

import SwiftUI

struct ShopView: View {
    /// Called after something is bought, with the item id.
    var onPurchased: (String) -> Void = { _ in }

    @State private var viewModel: ShopViewModel
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric private var artSize: CGFloat = 76
    @ScaledMetric private var cardWidth: CGFloat = 104

    init(user: UserModel? = nil,
         previewCoins: Int? = nil,
         onPurchased: @escaping (String) -> Void = { _ in }) {
        self.onPurchased = onPurchased
        _viewModel = State(initialValue: ShopViewModel(user: user, previewCoins: previewCoins))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Shop", showsBack: true, onBack: { dismiss() })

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
                ScrollView {
                    VStack(alignment: .leading, spacing: AppTheme.spacing + 8) {
                        CoinCard(coins: viewModel.coins)
                            .padding(.horizontal, AppTheme.screenPadding)

                        tabBar

                        ForEach(sections) { section in
                            ShopSectionRow(section: section,
                                           avatar: viewModel.avatar,
                                           pet: viewModel.pet,
                                           cardWidth: cardWidth,
                                           artSize: artSize,
                                           isOwned: viewModel.isOwned,
                                           canAfford: viewModel.canAfford) { item in
                                viewModel.select(item)
                            }
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, AppTheme.screenPadding)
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

    /// Same pill tabs as My Pet (Pet / Background).
    private var tabBar: some View {
        HStack(spacing: 8) {
            ForEach(ShopViewModel.Tab.allCases) { tab in
                let isSelected = viewModel.tab == tab
                Button(tab.rawValue) { withAnimation { viewModel.tab = tab } }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? .white : AppTheme.primary)
                    .padding(.horizontal, 16)
                    .frame(minHeight: AppTheme.minTapSize)
                    .background(isSelected ? AppTheme.primary : AppTheme.card, in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(.horizontal, AppTheme.screenPadding)
    }

    /// The current tab's items, grouped by kind in catalog order. Empty kinds are skipped.
    private var sections: [ShopSection] {
        var order: [ShopSection.Kind] = []
        var groups: [ShopSection.Kind: [ShopItem]] = [:]
        for item in viewModel.items {
            let kind = ShopSection.Kind(item)
            if groups[kind] == nil { order.append(kind) }
            groups[kind, default: []].append(item)
        }
        return order.map { ShopSection(kind: $0, items: groups[$0] ?? []) }
    }
}

// MARK: - Sections

private struct ShopSection: Identifiable {
    enum Kind: Hashable {
        case avatar(AvatarOption.Kind)
        case pet(PetOption.Kind)

        init(_ item: ShopItem) {
            switch item.source {
            case .avatar(let option): self = .avatar(option.kind)
            case .pet(let option):    self = .pet(option.kind)
            }
        }

        var title: String {
            switch self {
            case .avatar(let kind):
                switch kind {
                case .hair:          return "Hairstyles"
                case .hairColor:     return "Hair colours"
                case .outfit:        return "Outfits"
                case .outfitColor:   return "Outfit colours"
                case .jacket:        return "Jackets"
                case .jacketColor:   return "Jacket colours"
                case .accessory:     return "Accessories"
                case .headwear:      return "Headwear"
                case .headwearColor: return "Headwear colours"
                default:             return kind.rawValue.capitalized
                }
            case .pet(let kind):
                switch kind {
                case .type:   return "Pets"
                case .color:  return "Backgrounds"
                case .collar: return "Collars"
                case .hat:    return "Hats"
                }
            }
        }
    }

    let kind: Kind
    let items: [ShopItem]
    var id: Kind { kind }
}

/// Section title + item count, then a horizontal row of item cards.
private struct ShopSectionRow: View {
    let section: ShopSection
    let avatar: AvatarConfig
    let pet: PetConfig
    let cardWidth: CGFloat
    let artSize: CGFloat
    let isOwned: (ShopItem) -> Bool
    let canAfford: (ShopItem) -> Bool
    let onSelect: (ShopItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(section.kind.title)
                    .font(.title3.bold())
                    .foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(section.items.count == 1 ? "1 item" : "\(section.items.count) items")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.horizontal, AppTheme.screenPadding)

            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(section.items) { item in
                        ShopItemCard(item: item,
                                     avatar: avatar,
                                     pet: pet,
                                     width: cardWidth,
                                     artSize: artSize,
                                     isOwned: isOwned(item),
                                     canAfford: canAfford(item)) {
                            onSelect(item)
                        }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, AppTheme.screenPadding, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
        }
    }
}

// MARK: - Pieces

/// "Your coins" card at the top of the Shop.
private struct CoinCard: View {
    let coins: Int?

    var body: some View {
        HStack(spacing: AppTheme.spacing) {
            Image(systemName: "bitcoinsign.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(AppTheme.coin)
                .frame(width: 60, height: 60)
                .background(AppTheme.surface, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Your coins")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Text(coins.map(String.init) ?? "–")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("Earn more by doing quizzes")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(AppTheme.spacing + 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .animation(.default, value: coins)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(coins.map { "Your coins: \($0). Earn more by doing quizzes." } ?? "Coins loading")
    }
}

/// The item shown on the user's own avatar or pet. Colour items also get a
/// small dot of that colour in the corner.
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
                        ColourDot(hex: hex, size: size * 0.3)
                    }
                }
        case .pet(let option):
            PetView(pet: pet.applying(option), size: size)
                .overlay(alignment: .bottomLeading) {
                    if option.kind == .color, let hex = option.hex {
                        ColourDot(hex: hex, size: size * 0.3)
                    }
                }
        }
    }
}

private struct ColourDot: View {
    let hex: String
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(Color(hex: hex))
            .overlay { Circle().strokeBorder(AppTheme.surface, lineWidth: 2) }
            .frame(width: size, height: size)
    }
}

private struct ShopItemCard: View {
    let item: ShopItem
    let avatar: AvatarConfig
    let pet: PetConfig
    let width: CGFloat
    let artSize: CGFloat
    let isOwned: Bool
    let canAfford: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ShopItemArt(item: item, avatar: avatar, pet: pet, size: artSize)

                Text(item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                priceButton
            }
            .padding(10)
            .frame(width: width)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isOwned ? "\(item.name), owned"
                            : "\(item.name), \(item.price) coins\(canAfford ? "" : ", not enough coins")")
    }

    @ViewBuilder
    private var priceButton: some View {
        if isOwned {
            Text("Owned ✓")
                .font(.footnote.weight(.bold))
                .foregroundStyle(AppTheme.success)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(AppTheme.success.opacity(0.15), in: Capsule())
        } else {
            HStack(spacing: 4) {
                Image(systemName: "bitcoinsign.circle.fill")
                    .foregroundStyle(AppTheme.coin)
                Text("\(item.price)")
                    .foregroundStyle(AppTheme.textPrimary)
                    .monospacedDigit()
            }
            .font(.footnote.weight(.bold))
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(AppTheme.surface, in: Capsule())
            .opacity(canAfford ? 1 : 0.5)
        }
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
                .foregroundStyle(AppTheme.primary)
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
