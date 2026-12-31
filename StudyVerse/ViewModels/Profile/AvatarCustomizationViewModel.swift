//
//  AvatarCustomizationViewModel.swift
//  StudyVerse
//
//  Branch: Avatar-Customization
//  Owner: Maira Zaman
//
//  Holds the avatar being edited (`draft`). Two steps:
//    1) gender (only for users without a saved avatar, or after "Change"):
//       Female / Male with each one's default look, then Continue.
//    2) tabs: Skin, Hair, Color, Face, Outfit, Jacket, Accessory (+ Beard for
//       male); each tab shows one or more rows of options. Loads the user (if not passed in) and the coin
//  balance. Items that cost coins and are not in user.ownedItems are locked:
//  tapping one opens the buy sheet instead of selecting it.
//  Save writes users/{uid}.avatar through AvatarService.
//

import Foundation
import Observation

@MainActor
@Observable
final class AvatarCustomizationViewModel {
    enum Step: Equatable {
        case gender, customize
    }

    enum Tab: String, CaseIterable, Identifiable {
        case skin, hair, color, face, outfit, jacket, accessory, beard

        var id: String { rawValue }
        var title: String {
            switch self {
            case .skin:      return "Skin"
            case .hair:      return "Hair"
            case .color:     return "Color"
            case .face:      return "Expressions"
            case .outfit:    return "Outfit"
            case .jacket:    return "Jacket"
            case .accessory: return "Accessory"
            case .beard:     return "Beard"
            }
        }
    }

    /// One row of options inside a tab.
    struct Section: Identifiable {
        let title: String
        let kind: AvatarOption.Kind
        var isGrid = false               // long single lists use a grid, others a row
        var id: AvatarOption.Kind { kind }
    }

    enum State: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    var state: State = .loading
    var step: Step
    var tab: Tab = .skin
    /// Gender picked on the gender step (nil = not picked yet, new users).
    var pickedGender: AvatarConfig.Body?
    var draft: AvatarConfig
    var coins: Int?                      // nil until loaded
    var lockedItem: AvatarOption?        // shows the buy sheet
    var isSaving = false
    var isBuying = false
    var banner: FeedbackMessage?

    private(set) var user: UserModel?
    private var savedAvatar: AvatarConfig
    private let isPreview: Bool
    private let service: AvatarService?
    private let auth: AuthenticationService?

    /// Pass `user` when you already have it (ProfileView does). For SwiftUI
    /// previews pass `previewCoins` too, so nothing touches Firebase.
    init(user: UserModel? = nil,
         previewCoins: Int? = nil,
         service: AvatarService? = nil,
         auth: AuthenticationService? = nil) {
        self.user = user
        self.isPreview = previewCoins != nil
        self.coins = previewCoins
        self.service = isPreview ? nil : (service ?? .shared)
        self.auth = isPreview ? nil : (auth ?? .shared)
        let start = (user?.avatar ?? AvatarConfig()).resolved
        self.draft = start
        self.savedAvatar = start
        let isNew = user?.avatar.isUnset ?? true
        self.step = isNew ? .gender : .customize
        self.pickedGender = isNew ? nil : start.body
        if isPreview { state = .loaded }
    }

    // MARK: Loading

    func load() async {
        guard !isPreview, let service, let auth else { return }
        if user == nil {
            state = .loading
            do {
                let fetched = try await auth.fetchCurrentUser()
                user = fetched
                draft = fetched.avatar.resolved
                savedAvatar = draft
                step = fetched.avatar.isUnset ? .gender : .customize
                pickedGender = fetched.avatar.isUnset ? nil : draft.body
            } catch {
                state = .failed((error as? LocalizedError)?.errorDescription
                                ?? "Couldn't load your avatar. Please try again.")
                return
            }
        }
        state = .loaded
        // Coins are nice to have: if they fail, the screen still works.
        coins = try? await service.fetchCoinBalance()
    }

    // MARK: Options

    var ownedItems: [String] { user?.ownedItems ?? [] }

    /// Free and owned items first, locked (paid, not owned) items at the end.
    /// Each group keeps the catalog order.
    func options(for kind: AvatarOption.Kind) -> [AvatarOption] {
        let all = AvatarCatalog.options(for: kind, body: draft.body)
        return all.filter { !isLocked($0) } + all.filter(isLocked)
    }

    func isSelected(_ option: AvatarOption) -> Bool {
        option.kind == .face ? draft.id(for: .face) == option.id : draft.selected(option.kind) == option
    }

    func isLocked(_ option: AvatarOption) -> Bool {
        guard user?.role != .tutor else { return false }   // tutors get every item
        return !option.isOwned(by: ownedItems)
    }

    func select(_ option: AvatarOption) {
        if isLocked(option) {
            lockedItem = option
        } else {
            draft = draft.applying(option)
            if !tabs.contains(tab) { tab = .skin }        // e.g. Beard after switching to female
        }
    }

    /// Buys a locked item (ShopService takes the coins and adds it to
    /// ownedItems), then puts it on the avatar. Save still has to be tapped.
    func buy(_ option: AvatarOption) async {
        guard !isBuying else { return }
        isBuying = true
        defer { isBuying = false }
        do {
            if isPreview {
                coins = (coins ?? 0) - option.price
            } else {
                coins = try await ShopService.shared.purchase(itemID: option.shopItemID, price: option.price)
            }
            user?.ownedItems.append(option.shopItemID)
            draft = draft.applying(option)
            lockedItem = nil
            banner = .success("Bought \(option.name)!", "Tap Save to keep it on your avatar.")
        } catch {
            lockedItem = nil
            banner = .error("Couldn't buy \(option.name)", (error as? LocalizedError)?.errorDescription)
        }
    }

    /// The draft with `option` applied, for the little preview on each tile.
    func preview(with option: AvatarOption) -> AvatarConfig {
        draft.applying(option)
    }

    // MARK: Gender step

    /// What the avatar looks like with this gender (its default hair,
    /// outfit, earrings / no beard).
    /// Tile look: current skin, face, outfit and jacket with that gender's
    /// default hair (and earrings / no beard), so the two tiles differ clearly.
    func look(for body: AvatarConfig.Body) -> AvatarConfig {
        // New users see each gender's full default look (hair, colors, outfit).
        if isNew { return AvatarConfig(body: body).resolved }
        var look = draft.applying(AvatarCatalog.option(.body, id: body.rawValue, body: body))
        look.hair = AvatarCatalog.defaultID(for: .hair, body: body)
        look.headwear = "none"
        if body == .female { look.facialHair = "none" } else { look.earrings = "none" }
        if body == .female, look.selected(.earrings).id == "none" {
            look.earrings = AvatarCatalog.defaultID(for: .earrings, body: .female)
        }
        return look
    }

    /// Switching gender applies that gender's look (see AvatarConfig.applying).
    /// Picking the gender you already have keeps your current hair.
    func pickGender(_ body: AvatarConfig.Body) {
        pickedGender = body
        if isNew { draft = look(for: body); return }
        draft = draft.applying(AvatarCatalog.option(.body, id: body.rawValue, body: body))
    }

    func continueFromGender() {
        guard pickedGender != nil else { return }
        if !tabs.contains(tab) { tab = .skin }
        step = .customize
    }

    func changeGender() {
        pickedGender = draft.body
        step = .gender
    }

    private var isNew: Bool { user?.avatar.isUnset ?? true }

    var hasChanges: Bool { draft != savedAvatar || (user?.avatar.isUnset ?? true) }

    // MARK: Tabs

    /// Beard only for male.
    var tabs: [Tab] {
        Tab.allCases.filter { $0 != .beard || draft.body == .male }
    }

    func sections(for tab: Tab) -> [Section] {
        switch tab {
        case .skin:   return [Section(title: "Skin tone", kind: .skinTone, isGrid: true)]
        case .hair:   return [Section(title: "Hair style", kind: .hair, isGrid: true)]
        case .color:
            var rows: [Section] = []
            if draft.coversHair || draft.hasHat {
                let what = draft.hasHijab ? "Hijab" : draft.hasTurban ? "Turban" : "Hat"
                rows.append(Section(title: "\(what) color", kind: .headwearColor))
            }
            let showsBeard = draft.body == .male && draft.selected(.facialHair).id != "none" && !draft.hasHijab
            if !draft.coversHair || showsBeard {
                rows.append(Section(title: showsBeard && draft.coversHair ? "Beard color" : "Hair color",
                                    kind: .hairColor))
            }
            rows.append(Section(title: "Background", kind: .background))
            return rows
        case .face:
            return [Section(title: "Expressions", kind: .face)]
        case .outfit:
            return [Section(title: "Outfit", kind: .outfit), Section(title: "Outfit color", kind: .outfitColor)]
        case .jacket:
            var rows = [Section(title: "Jacket", kind: .jacket)]
            if draft.selected(.jacket).id != "none" { rows.append(Section(title: "Jacket color", kind: .jacketColor)) }
            return rows
        case .accessory:
            var rows = [Section(title: "Glasses", kind: .accessory)]
            if !draft.coversHair { rows.append(Section(title: "Hats", kind: .headwear)) }
            if draft.body == .female { rows.append(Section(title: "Earrings", kind: .earrings)) }
            return rows
        case .beard:
            return [Section(title: "Facial hair", kind: .facialHair, isGrid: true)]
        }
    }

    // MARK: Save

    /// Returns the saved avatar on success (ProfileView updates itself).
    func save() async -> AvatarConfig? {
        banner = nil
        let avatar = draft.resolved
        isSaving = true
        defer { isSaving = false }

        if !isPreview, let service {
            do {
                try await service.save(avatar)
            } catch {
                banner = .error("Couldn't save your avatar",
                                (error as? LocalizedError)?.errorDescription ?? "Please try again.")
                return nil
            }
        }
        savedAvatar = avatar
        user?.avatar = avatar
        banner = .success("Avatar saved!", "Looking good.")
        return avatar
    }
}
