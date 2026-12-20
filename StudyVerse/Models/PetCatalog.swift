//
//  PetCatalog.swift
//  StudyVerse
//
//  Branch: Pet-Shop
//  Owner: Maira Zaman
//
//  Every pet option: the pet itself, its color, collar and hat. Each option
//  has an id (saved in PetConfig, users/{uid}.pet), a display name and a
//  price in coins (0 = free). Paid options are unlocked when their
//  shopItemID ("pet.<kind>.<id>", e.g. "pet.hat.crown") is in
//  UserModel.ownedItems, the same way avatar items work.
//
//  Pets are drawn with SF Symbols, so no image files are needed.
//

import SwiftUI

// MARK: - Option

struct PetOption: Identifiable, Hashable {
    enum Kind: String, CaseIterable {
        case type, color, collar, hat

        var title: String {
            switch self {
            case .type:   return "Pet"
            case .color:  return "Color"
            case .collar: return "Collar"
            case .hat:    return "Hat"
            }
        }
    }

    let kind: Kind
    let id: String               // saved in PetConfig
    let name: String             // shown to the user
    var price: Int = 0           // coins, 0 = free
    var symbol: String? = nil    // SF Symbol (pet types and hats)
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
    static let types: [PetOption] = [
        PetOption(kind: .type, id: "cat",    name: "Cat",    symbol: "cat.fill"),
        PetOption(kind: .type, id: "dog",    name: "Dog",    symbol: "dog.fill"),
        PetOption(kind: .type, id: "bunny",  name: "Bunny",  symbol: "hare.fill"),
        PetOption(kind: .type, id: "bird",   name: "Bird",   price: 60, symbol: "bird.fill"),
        PetOption(kind: .type, id: "turtle", name: "Turtle", price: 80, symbol: "tortoise.fill"),
        PetOption(kind: .type, id: "fish",   name: "Fish",   price: 60, symbol: "fish.fill"),
    ]

    static let colors: [PetOption] = [
        PetOption(kind: .color, id: "orange", name: "Orange", hex: "#F29B4B"),
        PetOption(kind: .color, id: "brown",  name: "Brown",  hex: "#8B5E3C"),
        PetOption(kind: .color, id: "gray",   name: "Gray",   hex: "#8A8D99"),
        PetOption(kind: .color, id: "black",  name: "Black",  hex: "#2E2B3A"),
        PetOption(kind: .color, id: "pink",   name: "Pink",   price: 30, hex: "#F28DB2"),
        PetOption(kind: .color, id: "blue",   name: "Blue",   price: 30, hex: "#5199E4"),
        PetOption(kind: .color, id: "purple", name: "Purple", price: 40, hex: "#494381"),
        PetOption(kind: .color, id: "gold",   name: "Gold",   price: 60, hex: "#E3B23C"),
    ]

    static let collars: [PetOption] = [
        PetOption(kind: .collar, id: "none",  name: "None"),
        PetOption(kind: .collar, id: "red",   name: "Red",   hex: "#E5484D"),
        PetOption(kind: .collar, id: "green", name: "Green", price: 20, hex: "#3FA66B"),
        PetOption(kind: .collar, id: "blue",  name: "Blue",  price: 20, hex: "#3E7BD8"),
        PetOption(kind: .collar, id: "gold",  name: "Gold",  price: 50, hex: "#E3B23C"),
    ]

    static let hats: [PetOption] = [
        PetOption(kind: .hat, id: "none",     name: "None"),
        PetOption(kind: .hat, id: "star",     name: "Star",       symbol: "star.fill"),
        PetOption(kind: .hat, id: "grad",     name: "Grad cap",   price: 40, symbol: "graduationcap.fill"),
        PetOption(kind: .hat, id: "party",    name: "Party hat",  price: 40, symbol: "party.popper.fill"),
        PetOption(kind: .hat, id: "crown",    name: "Crown",      price: 80, symbol: "crown.fill"),
    ]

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
