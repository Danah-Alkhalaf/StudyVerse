//
//  PetCatalog.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  Every pet option: the pet itself, its color, neck item and hat. Each option
//  has an id (saved in PetConfig, users/{uid}.pet), a display name and a
//  price in coins (0 = free). Paid options are unlocked when their
//  shopItemID ("pet.<kind>.<id>", e.g. "pet.hat.crown") is in
//  UserModel.ownedItems, the same way avatar items work.
//
//  Pet art: Freepik.com (credited under the pet preview).
//

import SwiftUI

// MARK: - Option

struct PetOption: Identifiable, Hashable {
    enum Kind: String, CaseIterable {
        case type, color, collar, hat

        var title: String {
            switch self {
            case .type:   return "Pet"
            case .color:  return "Background"
            case .collar: return "Neck"     // raw value stays "collar" (Firestore, shop ids)
            case .hat:    return "Hat"
            }
        }
    }

    let kind: Kind
    let id: String               // saved in PetConfig
    let name: String             // shown to the user
    var price: Int = 0           // coins, 0 = free
    var symbol: String? = nil    // image name (pet types, neck items, hats)
    var hex: String? = nil       // colors and collars

    var isFree: Bool { price == 0 }
    var color: Color { Color(hex: hex ?? "#000000") }

    /// Id stored in UserModel.ownedItems once bought in the Shop.
    var shopItemID: String { "pet.\(kind.rawValue).\(id)" }

    func isOwned(by ownedItems: [String]) -> Bool {
        isFree || ownedItems.contains(shopItemID)
    }
}

// MARK: - Catalog

enum PetCatalog {
    // Cartoon pets (Pet art: Freepik.com). `symbol` is the image name in
    // Assets.xcassets/Pets.
    static let types: [PetOption] = [
        // The StudyVerse alien mascot: the default pet for everyone (free).
        // It wears its own cap and bow tie, so hats and neck items aren't drawn on it.
        PetOption(kind: .type, id: "alien",     name: "Alien",        symbol: "pet_alien"),
        PetOption(kind: .type, id: "cat",       name: "Cat",          symbol: "pet_cat"),
        PetOption(kind: .type, id: "dog",       name: "Dog",          symbol: "pet_dog"),
        PetOption(kind: .type, id: "bunny",     name: "Bunny",        symbol: "pet_bunny"),
        PetOption(kind: .type, id: "hamster",   name: "Hamster",      price: 40, symbol: "pet_hamster"),
        PetOption(kind: .type, id: "snowy",     name: "Snowy bunny",  price: 40, symbol: "pet_bunny2"),
        PetOption(kind: .type, id: "fox",       name: "Fox",          price: 60, symbol: "pet_fox"),
        PetOption(kind: .type, id: "brownbear", name: "Brown bear",   price: 60, symbol: "pet_brownbear"),
        PetOption(kind: .type, id: "raccoon",   name: "Raccoon",      price: 80, symbol: "pet_raccoon"),
        PetOption(kind: .type, id: "blackbear", name: "Black bear",   price: 80, symbol: "pet_blackbear"),
        PetOption(kind: .type, id: "polarbear", name: "Polar bear",   price: 100, symbol: "pet_polarbear"),
        PetOption(kind: .type, id: "panda",     name: "Panda",        price: 100, symbol: "pet_panda"),
        PetOption(kind: .type, id: "fennec",    name: "Fennec fox",   price: 120, symbol: "pet_fennec"),
    ]

    // Round background behind the pet (saved in PetConfig.color).
    static let colors: [PetOption] = [
        PetOption(kind: .color, id: "none",     name: "None"),
        PetOption(kind: .color, id: "white",    name: "White",    hex: "#FFFFFF"),
        PetOption(kind: .color, id: "blue",     name: "Blue",     hex: "#7495D3"),
        PetOption(kind: .color, id: "teal",     name: "Teal",     hex: "#46C3BD"),
        PetOption(kind: .color, id: "coral",    name: "Coral",    hex: "#FB9886"),
        PetOption(kind: .color, id: "mint",     name: "Mint",     hex: "#CDEEA8"),
        PetOption(kind: .color, id: "sky",      name: "Sky",      price: 20, hex: "#A1D3FC"),
        PetOption(kind: .color, id: "lilac",    name: "Lilac",    price: 20, hex: "#C7A0F2"),
        PetOption(kind: .color, id: "pink",     name: "Pink",     price: 20, hex: "#FFB6C3"),
        PetOption(kind: .color, id: "sunshine", name: "Sunshine", price: 30, hex: "#FFD36B"),
        PetOption(kind: .color, id: "studyverse", name: "StudyVerse", price: 40, hex: "#494381"),
    ]

    // Neck items and hats drawn on top of the pet (PetView, PetAccessoryLayout).
    // `symbol` is the image name in Assets.xcassets/Pets. "None" comes first so
    // the plain pet stays the default and old saved data stays valid.
    static let collars: [PetOption] = [
        PetOption(kind: .collar, id: "none",    name: "None"),
        PetOption(kind: .collar, id: "bandana", name: "Bandana",     price: 30, symbol: "pet_item_bandana"),
        PetOption(kind: .collar, id: "bell",    name: "Bell collar", price: 30, symbol: "pet_item_bell"),
        PetOption(kind: .collar, id: "bowtie",  name: "Bow tie",     price: 40, symbol: "pet_item_bowtie"),
        PetOption(kind: .collar, id: "scarf",   name: "Scarf",       price: 40, symbol: "pet_item_scarf"),
    ]
    static let hats: [PetOption] = [
        PetOption(kind: .hat, id: "none",    name: "None"),
        PetOption(kind: .hat, id: "beanie",  name: "Beanie",       price: 50, symbol: "pet_item_beanie"),
        PetOption(kind: .hat, id: "flowers", name: "Flower crown", price: 50, symbol: "pet_item_flowers"),
        PetOption(kind: .hat, id: "party",   name: "Party hat",    price: 60, symbol: "pet_item_party"),
        PetOption(kind: .hat, id: "crown",   name: "Crown",        price: 80, symbol: "pet_item_crown"),
    ]

    /// Tabs to show in the pet editor (kinds with more than one choice).
    static var editableKinds: [PetOption.Kind] {
        PetOption.Kind.allCases.filter { options(for: $0).count > 1 }
    }

    static func options(for kind: PetOption.Kind) -> [PetOption] {
        switch kind {
        case .type:   return types
        case .color:  return colors
        case .collar: return collars
        case .hat:    return hats
        }
    }

    /// The option with this id, or the first (default) one if it isn't found.
    static func option(_ kind: PetOption.Kind, id: String) -> PetOption {
        let all = options(for: kind)
        return all.first { $0.id == id } ?? all[0]
    }

    /// Every paid pet option, for the Shop.
    static var paidItems: [PetOption] {
        PetOption.Kind.allCases.flatMap(options(for:)).filter { !$0.isFree }
    }
}

// MARK: - Applying an option

extension PetConfig {
    func applying(_ option: PetOption) -> PetConfig {
        var copy = self
        switch option.kind {
        case .type:   copy.type = option.id
        case .color:  copy.color = option.id
        case .collar: copy.collar = option.id
        case .hat:    copy.hat = option.id
        }
        return copy
    }

    func id(for kind: PetOption.Kind) -> String {
        switch kind {
        case .type:   return type
        case .color:  return color
        case .collar: return collar
        case .hat:    return hat
        }
    }
}
