//
//  ShopViewModel.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  State for ShopView. The Shop lists every paid avatar item (for the
//  user's avatar body) and every paid pet item. Buying goes through
//  ShopService.purchase, which takes the coins and adds the item to
//  users/{uid}.ownedItems in one transaction.
//

import Foundation
import Observation

/// One thing that can be bought: an avatar option or a pet option.
struct ShopItem: Identifiable, Hashable {
    enum Source: Hashable {
        case avatar(AvatarOption)
        case pet(PetOption)
    }

    let source: Source

    var id: String {
        switch source {
        case .avatar(let option): return option.shopItemID
        case .pet(let option):    return option.shopItemID
        }
    }
    var name: String {
        switch source {
        case .avatar(let option): return option.name
        case .pet(let option):    return option.name
        }
    }
    var price: Int {
        switch source {
        case .avatar(let option): return option.price
        case .pet(let option):    return option.price
        }
    }
}

@MainActor
@Observable
final class ShopViewModel {
    enum Tab: String, CaseIterable, Identifiable {
        case avatar = "Avatar", pet = "Pet"
        var id: String { rawValue }
    }
    enum State: Equatable { case loading, loaded, failed(String) }

    var state: State = .loading
    var tab: Tab = .avatar
    var coins: Int?
    var itemToBuy: ShopItem?
    var isBuying = false
    var banner: FeedbackMessage?

    private(set) var user: UserModel?
    private let isPreview: Bool

    /// Avatar kinds that have paid items in the catalog.
    private static let avatarKinds: [AvatarOption.Kind] = [
        .hair, .hairColor, .outfit, .outfitColor, .jacket, .jacketColor, .accessory, .headwear, .headwearColor,
    ]

    init(user: UserModel? = nil, previewCoins: Int? = nil) {
        self.user = user
        self.isPreview = previewCoins != nil
        self.coins = previewCoins
        if isPreview { state = .loaded }
    }

    func load() async {
        guard !isPreview else { return }
        if user == nil {
            state = .loading
            do {
                user = try await AuthenticationService.shared.fetchCurrentUser()
            } catch {
                state = .failed((error as? LocalizedError)?.errorDescription
                                ?? "Couldn't load the Shop. Please try again.")
                return
            }
        }
        state = .loaded
        coins = try? await AvatarService.shared.fetchCoinBalance()
    }

    // MARK: Items

    var avatar: AvatarConfig { (user?.avatar ?? AvatarConfig()).resolved }
    var pet: PetConfig { user?.pet ?? PetConfig() }
    var ownedItems: [String] { user?.ownedItems ?? [] }

    var avatarItems: [ShopItem] {
        var seen = Set<String>()
        return Self.avatarKinds
            .flatMap { AvatarCatalog.options(for: $0, body: avatar.body) }
            .filter { !$0.isFree && seen.insert($0.shopItemID).inserted }
            .map { ShopItem(source: .avatar($0)) }
    }

    var petItems: [ShopItem] {
        PetCatalog.paidItems.map { ShopItem(source: .pet($0)) }
    }

    var items: [ShopItem] { tab == .avatar ? avatarItems : petItems }

    /// Tutors get every avatar and pet item for free.
    func isOwned(_ item: ShopItem) -> Bool { user?.role == .tutor || ownedItems.contains(item.id) }

    func canAfford(_ item: ShopItem) -> Bool { (coins ?? 0) >= item.price }

    func select(_ item: ShopItem) {
        guard !isOwned(item) else {
            banner = .success("You own \(item.name)",
                              tab == .avatar ? "Use it from Edit avatar." : "Use it from My Pet.")
            return
        }
        itemToBuy = item
    }

    // MARK: Buying

    func buy(_ item: ShopItem) async {
        guard !isBuying else { return }
        isBuying = true
        defer { isBuying = false }
        do {
            if isPreview {
                coins = (coins ?? 0) - item.price
            } else {
                coins = try await ShopService.shared.purchase(itemID: item.id, price: item.price)
            }
            user?.ownedItems.append(item.id)
            itemToBuy = nil
            banner = .success("Bought \(item.name)!",
                              tab == .avatar ? "Use it from Edit avatar." : "Use it from My Pet.")
        } catch {
            itemToBuy = nil
            banner = .error("Couldn't buy \(item.name)", (error as? LocalizedError)?.errorDescription)
        }
    }
}
