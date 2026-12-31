//
//  PetCustomizationViewModel.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  State for PetCustomizationView: the pet being edited (draft), its name,
//  the coin balance and which options are locked. Locked (paid, not owned)
//  options open a buy sheet; buying goes through ShopService.
//

import Foundation
import Observation

@MainActor
@Observable
final class PetCustomizationViewModel {
    enum State: Equatable { case loading, loaded, failed(String) }

    var state: State = .loading
    var tab: PetOption.Kind = .type
    var draft: PetConfig
    var coins: Int?
    var itemToBuy: PetOption?          // shows the buy sheet
    var isSaving = false
    var isBuying = false
    var banner: FeedbackMessage?

    private(set) var user: UserModel?
    private var saved: PetConfig
    private let isPreview: Bool

    static let maxNameLength = 20

    init(user: UserModel? = nil, previewCoins: Int? = nil) {
        self.user = user
        self.isPreview = previewCoins != nil
        self.coins = previewCoins
        let start = user?.pet ?? PetConfig()
        self.draft = start
        self.saved = start
        if isPreview { state = .loaded }
    }

    // MARK: Loading

    func load() async {
        guard !isPreview else { return }
        if user == nil {
            state = .loading
            do {
                let fetched = try await AuthenticationService.shared.fetchCurrentUser()
                user = fetched
                draft = fetched.pet
                saved = fetched.pet
            } catch {
                state = .failed((error as? LocalizedError)?.errorDescription
                                ?? "Couldn't load your pet. Please try again.")
                return
            }
        }
        state = .loaded
        coins = try? await AvatarService.shared.fetchCoinBalance()
    }

    // MARK: Options

    var ownedItems: [String] { user?.ownedItems ?? [] }

    /// Free and owned options first, locked ones at the end.
    func options(for kind: PetOption.Kind) -> [PetOption] {
        let all = PetCatalog.options(for: kind)
        return all.filter { !isLocked($0) } + all.filter(isLocked)
    }

    func isLocked(_ option: PetOption) -> Bool {
        guard user?.role != .tutor else { return false }   // tutors get every item
        return !option.isOwned(by: ownedItems)
    }

    func isSelected(_ option: PetOption) -> Bool { draft.id(for: option.kind) == option.id }

    func preview(with option: PetOption) -> PetConfig { draft.applying(option) }

    func select(_ option: PetOption) {
        if isLocked(option) {
            itemToBuy = option
        } else {
            draft = draft.applying(option)
        }
    }

    // MARK: Name

    var nameError: String? {
        let trimmed = draft.name.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return "Give your pet a name." }
        if trimmed.count > Self.maxNameLength { return "Use \(Self.maxNameLength) characters or fewer." }
        return nil
    }

    // MARK: Buying

    func canAfford(_ option: PetOption) -> Bool { (coins ?? 0) >= option.price }

    func buy(_ option: PetOption) async {
        guard !isBuying else { return }
        isBuying = true
        defer { isBuying = false }
        do {
            if !isPreview {
                coins = try await ShopService.shared.purchase(itemID: option.shopItemID, price: option.price)
            } else {
                coins = (coins ?? 0) - option.price
            }
            user?.ownedItems.append(option.shopItemID)
            draft = draft.applying(option)
            itemToBuy = nil
            banner = .success("Bought \(option.name)!", "Tap Save to keep it on your pet.")
        } catch {
            itemToBuy = nil
            banner = .error("Couldn't buy \(option.name)",
                            (error as? LocalizedError)?.errorDescription)
        }
    }

    // MARK: Saving

    var hasChanges: Bool { draft != saved }

    /// Returns the saved pet, or nil if saving failed.
    func save() async -> PetConfig? {
        guard nameError == nil else { return nil }
        draft.name = draft.name.trimmingCharacters(in: .whitespaces)
        isSaving = true
        defer { isSaving = false }
        do {
            if !isPreview { try await ShopService.shared.savePet(draft) }
            saved = draft
            user?.pet = draft
            banner = .success("Pet saved!")
            return draft
        } catch {
            banner = .error("Couldn't save your pet", (error as? LocalizedError)?.errorDescription)
            return nil
        }
    }
}
