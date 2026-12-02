//
//  AvatarCatalog.swift
//  StudyVerse
//
//  Branch: Avatar-Customization
//  Owner: Maira Zaman
//
//  Every avatar option the user can pick: id, display name and price in
//  coins (0 = free). The `id` is the value saved in AvatarConfig
//  (users/{uid}.avatar); for art parts it is the Avataaars part name.
//  Paid items are unlocked when their `shopItemID` ("avatar.<kind>.<id>",
//  e.g. "avatar.outfit.blazerAndShirt") is in UserModel.ownedItems. The Shop
//  will add these ids when it is built.
//
//  Eyes / eyebrows / mouth store Avataaars part names directly (there,
//  "default" is a real part).
//  "default" (and unknown ids) map to the catalog default for the body:
//  female -> long hair, scoop-neck tee; male -> short hair, crew-neck tee.
//
//  Art: "Avataaars" by Pablo Stanley (https://avataaars.com/), free for
//  personal and commercial use. See Avataaars/AvataaarsRenderer.swift.
//

import SwiftUI

// MARK: - Option

struct AvatarOption: Identifiable, Hashable {
    enum Kind: String, CaseIterable {
        case body, skinTone, hair, hairColor, headwearColor
        case outfit, outfitColor, accessory, headwear, facialHair, earrings
        case eyes, eyebrows, mouth, jacket, jacketColor
        case face            // preset, saved as eyes + eyebrows + mouth
        case background      // circle behind the avatar
    }

    let kind: Kind
    let id: String          // saved in AvatarConfig
    let name: String        // shown to the user
    var price: Int = 0      // coins, 0 = free
    var hex: String? = nil  // for color options

    var isFree: Bool { price == 0 }
    var color: Color { Color(hex: hex ?? "#000000") }

    /// Id stored in UserModel.ownedItems once bought in the Shop.
    var shopItemID: String { "avatar.\(kind.rawValue).\(id)" }

    func isOwned(by ownedItems: [String]) -> Bool {
        isFree || ownedItems.contains(shopItemID)
    }
}

// MARK: - Catalog

enum AvatarCatalog {
    typealias Kind = AvatarOption.Kind

    static let bodies: [AvatarOption] = [
        AvatarOption(kind: .body, id: AvatarConfig.Body.female.rawValue, name: "Female"),
        AvatarOption(kind: .body, id: AvatarConfig.Body.male.rawValue, name: "Male"),
    ]

    static let skinTones: [AvatarOption] = [
        AvatarOption(kind: .skinTone, id: "porcelain", name: "Porcelain", hex: "#F9E0CF"),
        AvatarOption(kind: .skinTone, id: "light",     name: "Light",     hex: "#FFDBB4"),
        AvatarOption(kind: .skinTone, id: "fair",      name: "Fair",      hex: "#EDB98A"),
        AvatarOption(kind: .skinTone, id: "medium",    name: "Medium",    hex: "#D08B5B"),
        AvatarOption(kind: .skinTone, id: "tan",       name: "Tan",       hex: "#C68642"),
        AvatarOption(kind: .skinTone, id: "brown",     name: "Brown",     hex: "#AE5D29"),
        AvatarOption(kind: .skinTone, id: "deep",      name: "Deep",      hex: "#614335"),
    ]

    // Hair styles (Avataaars "top" parts). Hijab and Turban are normal options.
    private static let longHair: [AvatarOption] = [
        AvatarOption(kind: .hair, id: "straight01",        name: "Long"),
        AvatarOption(kind: .hair, id: "longButNotTooLong", name: "Shoulder length"),
        AvatarOption(kind: .hair, id: "straight02",        name: "Sleek"),
        AvatarOption(kind: .hair, id: "straightAndStrand", name: "Side strand"),
        AvatarOption(kind: .hair, id: "curvy",             name: "Wavy"),
        AvatarOption(kind: .hair, id: "bob",               name: "Bob"),
        AvatarOption(kind: .hair, id: "bun",               name: "Bun"),
        AvatarOption(kind: .hair, id: "curly",             name: "Curly"),
        AvatarOption(kind: .hair, id: "fro",               name: "Afro"),
        AvatarOption(kind: .hair, id: "froBand",           name: "Afro + band", price: 40),
        AvatarOption(kind: .hair, id: "dreads",            name: "Long locs",   price: 40),
        AvatarOption(kind: .hair, id: "miaWallace",        name: "Bangs bob",   price: 40),
        AvatarOption(kind: .hair, id: "bigHair",           name: "Big hair",    price: 50),
        AvatarOption(kind: .hair, id: "frida",             name: "Flower braid", price: 60),
    ]
    private static let shortHair: [AvatarOption] = [
        AvatarOption(kind: .hair, id: "shortFlat",            name: "Short"),
        AvatarOption(kind: .hair, id: "shortRound",           name: "Round crop"),
        AvatarOption(kind: .hair, id: "shortWaved",           name: "Short waves"),
        AvatarOption(kind: .hair, id: "shortCurly",           name: "Short curly"),
        AvatarOption(kind: .hair, id: "theCaesar",            name: "Caesar"),
        AvatarOption(kind: .hair, id: "theCaesarAndSidePart", name: "Side part"),
        AvatarOption(kind: .hair, id: "sides",                name: "Sides"),
        AvatarOption(kind: .hair, id: "dreads01",             name: "Short locs"),
        AvatarOption(kind: .hair, id: "dreads02",             name: "Twists"),
        AvatarOption(kind: .hair, id: "frizzle",              name: "Frizzle"),
        AvatarOption(kind: .hair, id: "shaggy",               name: "Shaggy",       price: 40),
        AvatarOption(kind: .hair, id: "shaggyMullet",         name: "Mullet",       price: 50),
        AvatarOption(kind: .hair, id: "shavedSides",          name: "Shaved sides", price: 40),
        AvatarOption(kind: .hair, id: "bald",                 name: "Bald"),
    ]
    private static let coveredHair: [AvatarOption] = [
        AvatarOption(kind: .hair, id: "hijab",  name: "Hijab"),
        AvatarOption(kind: .hair, id: "turban", name: "Turban"),
    ]

    static let hairColors: [AvatarOption] = [
        AvatarOption(kind: .hairColor, id: "black",      name: "Black",       hex: "#2C1B18"),
        AvatarOption(kind: .hairColor, id: "darkBrown",  name: "Dark brown",  hex: "#4A312C"),
        AvatarOption(kind: .hairColor, id: "brown",      name: "Brown",       hex: "#724133"),
        AvatarOption(kind: .hairColor, id: "auburn",     name: "Auburn",      hex: "#A55728"),
        AvatarOption(kind: .hairColor, id: "lightBrown", name: "Light brown", hex: "#B58143"),
        AvatarOption(kind: .hairColor, id: "red",        name: "Red",         hex: "#C93305"),
        AvatarOption(kind: .hairColor, id: "blonde",     name: "Blonde",      hex: "#D6B370"),
        AvatarOption(kind: .hairColor, id: "platinum",   name: "Platinum",    hex: "#ECDCBF"),
        AvatarOption(kind: .hairColor, id: "silver",     name: "Silver",      price: 30, hex: "#E8E1E1"),
        AvatarOption(kind: .hairColor, id: "pink",       name: "Pink",        price: 30, hex: "#F59797"),
        AvatarOption(kind: .hairColor, id: "blue",       name: "Blue",        price: 30, hex: "#5199E4"),
        AvatarOption(kind: .hairColor, id: "purple",     name: "Purple",      price: 30, hex: "#8E6BD8"),
    ]

    /// Fabric colors, used for outfits and for hijab / turban / hats.
    private static func fabrics(_ kind: Kind) -> [AvatarOption] {
        [
            AvatarOption(kind: kind, id: "charcoal",   name: "Charcoal",   hex: "#262E33"),
            AvatarOption(kind: kind, id: "slate",      name: "Slate",      hex: "#3C4F5C"),
            AvatarOption(kind: kind, id: "navy",       name: "Navy",       hex: "#25557C"),
            AvatarOption(kind: kind, id: "blue",       name: "Blue",       hex: "#5199E4"),
            AvatarOption(kind: kind, id: "sky",        name: "Sky",        hex: "#65C9FF"),
            AvatarOption(kind: kind, id: "babyBlue",   name: "Baby blue",  hex: "#B1E2FF"),
            AvatarOption(kind: kind, id: "mint",       name: "Mint",       hex: "#A7FFC4"),
            AvatarOption(kind: kind, id: "white",      name: "White",      hex: "#FFFFFF"),
            AvatarOption(kind: kind, id: "lightGray",  name: "Light gray", hex: "#E6E6E6"),
            AvatarOption(kind: kind, id: "gray",       name: "Gray",       hex: "#929598"),
            AvatarOption(kind: kind, id: "beige",      name: "Beige",      hex: "#FFDEB5"),
            AvatarOption(kind: kind, id: "rose",       name: "Rose",       hex: "#FFAFB9"),
            AvatarOption(kind: kind, id: "lemon",      name: "Lemon",      hex: "#FFFFB1"),
            AvatarOption(kind: kind, id: "hotPink",    name: "Hot pink",   price: 30, hex: "#FF488E"),
            AvatarOption(kind: kind, id: "coral",      name: "Coral",      price: 30, hex: "#FF5C5C"),
            AvatarOption(kind: kind, id: "studyverse", name: "StudyVerse", price: 40, hex: "#494381"),
        ]
    }
    static let outfitColors = fabrics(.outfitColor)
    static let headwearColors = fabrics(.headwearColor)
    static let jacketColors = fabrics(.jacketColor) + [
        AvatarOption(kind: .jacketColor, id: "denim",   name: "Denim",   hex: "#4E6E9E"),
        AvatarOption(kind: .jacketColor, id: "olive",   name: "Olive",   hex: "#6B7A4B"),
        AvatarOption(kind: .jacketColor, id: "camel",   name: "Camel",   hex: "#C19A6B"),
        AvatarOption(kind: .jacketColor, id: "leather", name: "Brown leather", price: 30, hex: "#6B4226"),
    ]

    /// Worn over the outfit (StudyVerse art in the Avataaars style).
    static let jackets: [AvatarOption] = [
        AvatarOption(kind: .jacket, id: "none",       name: "None"),
        AvatarOption(kind: .jacket, id: "blazer",     name: "Blazer"),
        AvatarOption(kind: .jacket, id: "denim",      name: "Denim jacket"),
        AvatarOption(kind: .jacket, id: "cardigan",   name: "Cardigan"),
        AvatarOption(kind: .jacket, id: "openHoodie", name: "Open hoodie",    price: 40),
        AvatarOption(kind: .jacket, id: "bomber",     name: "Bomber jacket",  price: 50),
        AvatarOption(kind: .jacket, id: "leather",    name: "Leather jacket", price: 80),
    ]

    // Face: StudyVerse face parts (female / male versions are picked by the
    // renderer). Calm, professional variations only.
    static let eyes: [AvatarOption] = [
        AvatarOption(kind: .eyes, id: "open",   name: "Open"),
        AvatarOption(kind: .eyes, id: "happy",  name: "Smiling"),
        AvatarOption(kind: .eyes, id: "soft",   name: "Soft"),
        AvatarOption(kind: .eyes, id: "side",   name: "Side glance"),
        AvatarOption(kind: .eyes, id: "wink",   name: "Wink"),
        AvatarOption(kind: .eyes, id: "closed", name: "Closed"),
    ]
    static let eyebrows: [AvatarOption] = [
        AvatarOption(kind: .eyebrows, id: "natural",  name: "Natural"),
        AvatarOption(kind: .eyebrows, id: "straight", name: "Straight"),
        AvatarOption(kind: .eyebrows, id: "raised",   name: "Raised"),
        AvatarOption(kind: .eyebrows, id: "soft",     name: "Soft"),
        AvatarOption(kind: .eyebrows, id: "focused",  name: "Focused"),
        AvatarOption(kind: .eyebrows, id: "curious",  name: "Curious"),
    ]
    static let mouths: [AvatarOption] = [
        AvatarOption(kind: .mouth, id: "smile",   name: "Gentle smile"),
        AvatarOption(kind: .mouth, id: "soft",    name: "Soft smile"),
        AvatarOption(kind: .mouth, id: "neutral", name: "Neutral"),
        AvatarOption(kind: .mouth, id: "bright",  name: "Warm smile"),
        AvatarOption(kind: .mouth, id: "smirk",   name: "Half smile"),
    ]
    /// Pastel circle behind the avatar (free).
    static let backgrounds: [AvatarOption] = [
        AvatarOption(kind: .background, id: "lightBlue", name: "Light blue", hex: "#BFDDF0"),
        AvatarOption(kind: .background, id: "lavender",  name: "Lavender",   hex: "#D2C8EC"),
        AvatarOption(kind: .background, id: "mint",      name: "Mint",       hex: "#BFE6D6"),
        AvatarOption(kind: .background, id: "pink",      name: "Pink",       hex: "#F3C6D6"),
        AvatarOption(kind: .background, id: "butter",    name: "Butter yellow", hex: "#F7E3A1"),
        AvatarOption(kind: .background, id: "peach",     name: "Peach",      hex: "#F8D0B8"),
        AvatarOption(kind: .background, id: "grey",      name: "Grey",       hex: "#DCDFE3"),
    ]

    /// Complete, professional-looking faces shown in the Face tab.
    struct FacePreset {
        let id: String
        let name: String
        let eyes: String
        let eyebrows: String
        let mouth: String
    }

    static let facePresets: [FacePreset] = [
        FacePreset(id: "friendly",   name: "Friendly",   eyes: "open",   eyebrows: "natural",  mouth: "smile"),
        FacePreset(id: "calm",       name: "Calm",       eyes: "soft",   eyebrows: "soft",     mouth: "soft"),
        FacePreset(id: "confident",  name: "Confident",  eyes: "open",   eyebrows: "straight", mouth: "smirk"),
        FacePreset(id: "cheerful",   name: "Cheerful",   eyes: "happy",  eyebrows: "raised",   mouth: "bright"),
        FacePreset(id: "focused",    name: "Focused",    eyes: "open",   eyebrows: "focused",  mouth: "neutral"),
        FacePreset(id: "happy",      name: "Happy",      eyes: "happy",  eyebrows: "natural",  mouth: "bright"),
        FacePreset(id: "wink",       name: "Wink",       eyes: "wink",   eyebrows: "natural",  mouth: "smirk"),
        FacePreset(id: "thoughtful", name: "Thoughtful", eyes: "side",   eyebrows: "curious",  mouth: "soft"),
        FacePreset(id: "serious",    name: "Serious",    eyes: "open",   eyebrows: "straight", mouth: "neutral"),
        FacePreset(id: "relaxed",    name: "Relaxed",    eyes: "closed", eyebrows: "soft",     mouth: "smile"),
    ]
    static let faces: [AvatarOption] = facePresets.map { AvatarOption(kind: .face, id: $0.id, name: $0.name) }

    static func facePreset(_ id: String) -> FacePreset? {
        facePresets.first { $0.id == id }
    }

    /// Avataaars clothing; "graphic…" ids are the graphic tee with a print.
    static let outfits: [AvatarOption] = [
        AvatarOption(kind: .outfit, id: "shirtCrewNeck",    name: "Crew neck tee"),
        AvatarOption(kind: .outfit, id: "shirtScoopNeck",   name: "Scoop neck tee"),
        AvatarOption(kind: .outfit, id: "shirtVNeck",       name: "V-neck tee"),
        AvatarOption(kind: .outfit, id: "hoodie",           name: "Hoodie"),
        AvatarOption(kind: .outfit, id: "collarAndSweater", name: "Collar shirt + sweater"),
        AvatarOption(kind: .outfit, id: "graphicBear",      name: "Bear tee"),
        AvatarOption(kind: .outfit, id: "overall",          name: "Overall",          price: 40),
        AvatarOption(kind: .outfit, id: "blazerAndShirt",   name: "Blazer + shirt",   price: 60),
        AvatarOption(kind: .outfit, id: "blazerAndSweater", name: "Blazer + sweater", price: 60),
        AvatarOption(kind: .outfit, id: "graphicPizza",     name: "Pizza tee",        price: 30),
        AvatarOption(kind: .outfit, id: "graphicDeer",      name: "Deer tee",         price: 30),
        AvatarOption(kind: .outfit, id: "graphicHola",      name: "Hola tee",         price: 30),
        AvatarOption(kind: .outfit, id: "graphicDiamond",   name: "Diamond tee",      price: 40),
        AvatarOption(kind: .outfit, id: "graphicSkullOutline", name: "Skull tee",     price: 40),
    ]

    static let glasses: [AvatarOption] = [
        AvatarOption(kind: .accessory, id: "none",           name: "None"),
        AvatarOption(kind: .accessory, id: "prescription01", name: "Classic"),
        AvatarOption(kind: .accessory, id: "prescription02", name: "Square"),
        AvatarOption(kind: .accessory, id: "round",          name: "Round"),
        AvatarOption(kind: .accessory, id: "kurt",           name: "Retro",      price: 40),
        AvatarOption(kind: .accessory, id: "wayfarers",      name: "Wayfarers",  price: 50),
        AvatarOption(kind: .accessory, id: "sunglasses",     name: "Sunglasses", price: 40),
    ]

    static let hats: [AvatarOption] = [
        AvatarOption(kind: .headwear, id: "none",        name: "None"),
        AvatarOption(kind: .headwear, id: "winterHat03", name: "Beanie"),
        AvatarOption(kind: .headwear, id: "winterHat02", name: "Ear-flap hat", price: 50),
        AvatarOption(kind: .headwear, id: "winterHat1",  name: "Winter hat",     price: 50),
        AvatarOption(kind: .headwear, id: "winterHat04", name: "Cuffed beanie",     price: 80),
        AvatarOption(kind: .headwear, id: "hat",         name: "Hat",            price: 60),
    ]

    static let facialHair: [AvatarOption] = [
        AvatarOption(kind: .facialHair, id: "none",            name: "None"),
        AvatarOption(kind: .facialHair, id: "beardLight",      name: "Light beard"),
        AvatarOption(kind: .facialHair, id: "beardMedium",     name: "Full beard"),
        AvatarOption(kind: .facialHair, id: "moustacheFancy",  name: "Moustache"),
        AvatarOption(kind: .facialHair, id: "beardMajestic",   name: "Majestic beard",   price: 60),
        AvatarOption(kind: .facialHair, id: "moustacheMagnum", name: "Magnum moustache", price: 40),
    ]

    static let earrings: [AvatarOption] = [
        AvatarOption(kind: .earrings, id: "none",   name: "None"),
        AvatarOption(kind: .earrings, id: "studs",  name: "Studs"),
        AvatarOption(kind: .earrings, id: "hoops",  name: "Hoops"),
        AvatarOption(kind: .earrings, id: "pearls", name: "Pearls", price: 40),
        AvatarOption(kind: .earrings, id: "gems",   name: "Gems",   price: 80),
    ]

    /// All options of a kind. Hair is ordered for the body (long styles
    /// first for female, short first for male).
    static func options(for kind: Kind, body: AvatarConfig.Body = .female) -> [AvatarOption] {
        switch kind {
        case .body:          return bodies
        case .skinTone:      return skinTones
        case .hair:          return body == .female ? longHair + coveredHair + shortHair
                                                    : shortHair + coveredHair + longHair
        case .hairColor:     return hairColors
        case .headwearColor: return headwearColors
        case .outfit:        return outfits
        case .outfitColor:   return outfitColors
        case .accessory:     return glasses
        case .headwear:      return hats
        case .facialHair:    return facialHair
        case .earrings:      return earrings
        case .eyes:          return eyes
        case .eyebrows:      return eyebrows
        case .mouth:         return mouths
        case .jacket:        return jackets
        case .jacketColor:   return jacketColors
        case .face:          return faces
        case .background:    return backgrounds
        }
    }

    /// Default id per kind; hair and outfit differ by body.
    static func defaultID(for kind: Kind, body: AvatarConfig.Body) -> String {
        switch kind {
        case .body:          return body.rawValue
        case .skinTone:      return "fair"
        case .hair:          return body == .female ? "straight01" : "shortFlat"
        case .hairColor:     return "darkBrown"
        case .headwearColor: return "navy"
        case .outfit:        return body == .female ? "shirtScoopNeck" : "shirtCrewNeck"
        case .outfitColor:   return "blue"
        case .earrings:      return body == .female ? "studs" : "none"
        case .eyes:          return "open"
        case .eyebrows:      return "natural"
        case .mouth:         return "smile"
        case .background:    return "lightBlue"
        case .jacketColor:   return "charcoal"
        case .face:          return "friendly"
        case .accessory, .headwear, .facialHair, .jacket:
            return "none"
        }
    }

    /// The option saved for `kind`, or the body default when the id is
    /// unknown or still the "default" placeholder.
    static func option(_ kind: Kind, id: String, body: AvatarConfig.Body) -> AvatarOption {
        let all = options(for: kind, body: body)
        if let match = all.first(where: { $0.id == id }) { return match }
        let fallback = defaultID(for: kind, body: body)
        return all.first { $0.id == fallback } ?? all[0]
    }
}

// MARK: - AvatarConfig helpers

extension AvatarConfig {
    /// The value of one field, as a catalog id.
    func id(for kind: AvatarOption.Kind) -> String {
        switch kind {
        case .body:          return body.rawValue
        case .skinTone:      return skinTone
        case .hair:          return hair
        case .hairColor:     return hairColor
        case .headwearColor: return headwearColor
        case .outfit:        return outfit
        case .outfitColor:   return outfitColor
        case .accessory:     return accessory
        case .headwear:      return headwear
        case .facialHair:    return facialHair
        case .earrings:      return earrings
        case .eyes:          return eyes
        case .eyebrows:      return eyebrows
        case .mouth:         return mouth
        case .jacket:        return jacket
        case .jacketColor:   return jacketColor
        case .face:
            return AvatarCatalog.facePresets.first {
                $0.eyes == eyes && $0.eyebrows == eyebrows && $0.mouth == mouth
            }?.id ?? "custom"
        case .background:    return background
        }
    }

    func selected(_ kind: AvatarOption.Kind) -> AvatarOption {
        AvatarCatalog.option(kind, id: id(for: kind), body: body)
    }

    var hairID: String { selected(.hair).id }
    var hasHijab: Bool { hairID == "hijab" }
    var hasTurban: Bool { hairID == "turban" }
    var coversHair: Bool { hasHijab || hasTurban }
    var hasHat: Bool { !coversHair && selected(.headwear).id != "none" }

    /// A copy with one option applied (plus the rules that keep it sensible).
    func applying(_ option: AvatarOption) -> AvatarConfig {
        var copy = self
        switch option.kind {
        case .body:
            // Switching gender applies that gender's look: its default hair
            // (also replaces hijab / turban), earrings only for female, beard
            // only for male. Hats are taken off so the new hair shows. Skin,
            // face, outfit, jacket, glasses and all colors are kept.
            let newBody = Body(rawValue: option.id) ?? .female
            guard newBody != body else { return copy }
            copy.body = newBody
            copy.hair = AvatarCatalog.defaultID(for: .hair, body: newBody)
            copy.headwear = "none"
            if newBody == .male {
                copy.earrings = "none"
            } else {
                copy.facialHair = "none"
                if selected(.earrings).id == "none" {
                    copy.earrings = AvatarCatalog.defaultID(for: .earrings, body: .female)
                }
            }
        case .hair:
            copy.hair = option.id
            if option.id == "hijab" || option.id == "turban" { copy.headwear = "none" }
        default:
            copy.set(option.kind, option.id)
        }
        return copy
    }

    private mutating func set(_ kind: AvatarOption.Kind, _ id: String) {
        switch kind {
        case .body:          body = Body(rawValue: id) ?? body
        case .skinTone:      skinTone = id
        case .hair:          hair = id
        case .hairColor:     hairColor = id
        case .headwearColor: headwearColor = id
        case .outfit:        outfit = id
        case .outfitColor:   outfitColor = id
        case .accessory:     accessory = id
        case .headwear:      headwear = id
        case .facialHair:    facialHair = id
        case .earrings:      earrings = id
        case .eyes:          eyes = id
        case .eyebrows:      eyebrows = id
        case .mouth:         mouth = id
        case .jacket:        jacket = id
        case .jacketColor:   jacketColor = id
        case .face:
            if let preset = AvatarCatalog.facePreset(id) {
                eyes = preset.eyes; eyebrows = preset.eyebrows; mouth = preset.mouth
            }
        case .background:    background = id
        }
    }

    /// Replaces "default" placeholders with real catalog ids (done on save,
    /// so a saved avatar is never mistaken for "no avatar yet").
    var resolved: AvatarConfig {
        var copy = self
        for kind in AvatarOption.Kind.allCases where kind != .body && kind != .face {
            copy.set(kind, selected(kind).id)
        }
        return copy
    }

    /// True while the user has never saved an avatar (all placeholders).
    var isUnset: Bool { self == AvatarConfig() }

    /// What the renderer needs: Avataaars part names and hex colors.
    /// The pastel circle behind the avatar.
    var backgroundColor: Color { selected(.background).color }

    var avataaarsSpec: AvataaarsSpec {
        let outfitID = selected(.outfit).id
        let isGraphic = outfitID.hasPrefix("graphic")
        let graphic = isGraphic
            ? outfitID.dropFirst("graphic".count).prefix(1).lowercased() + outfitID.dropFirst("graphic".count + 1)
            : nil

        let top: String?
        if coversHair { top = hairID }
        else if hasHat { top = selected(.headwear).id }
        else { top = hairID == "bald" ? nil : hairID }

        let glasses = selected(.accessory).id
        let beard = selected(.facialHair).id
        let rings = selected(.earrings).id
        let jacketID = selected(.jacket).id
        let g = body == .female ? "f" : "m"
        // Brows follow the hair color, a bit darker (and dark under a hijab /
        // turban, where the hair color isn't shown).
        let browHex = coversHair ? "#3A2A25" : Self.darken(selected(.hairColor).hex ?? "#4A312C", by: 0.4)
        // Subtle pink lips for female, a little deeper on darker skin.
        let deepSkin = ["brown", "deep"].contains(selected(.skinTone).id)
        let lipHex = deepSkin ? "#B8646C" : "#E48A92"

        return AvataaarsSpec(
            top: top,
            clothing: isGraphic ? "graphicShirt" : outfitID,
            clothingGraphic: graphic,
            accessories: glasses == "none" ? nil : glasses,
            facialHair: (body == .male && !hasHijab && beard != "none") ? beard : nil,
            earrings: (body == .female && rings != "none") ? rings : nil,
            jacket: jacketID == "none" ? nil : jacketID,
            head: g,
            eyes: "\(selected(.eyes).id)-\(g)",
            eyebrows: "\(selected(.eyebrows).id)-\(g)",
            mouth: "\(selected(.mouth).id)-\(g)",
            nose: "default-\(g)",
            skin: selected(.skinTone).hex ?? "#EDB98A",
            hair: selected(.hairColor).hex ?? "#4A312C",
            hat: selected(.headwearColor).hex ?? "#25557C",
            clothes: selected(.outfitColor).hex ?? "#5199E4",
            jacketColor: selected(.jacketColor).hex ?? "#262E33",
            brow: browHex,
            lip: lipHex
        )
    }

    /// "#RRGGBB" made darker by `amount` (0...1).
    static func darken(_ hex: String, by amount: Double) -> String {
        let raw = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard raw.count == 6, let value = UInt32(raw, radix: 16) else { return hex }
        let channels = [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF]
        let darker = channels.map { UInt32(Double($0) * (1 - amount)) }
        return String(format: "#%02X%02X%02X", darker[0], darker[1], darker[2])
    }

    /// Short spoken description, e.g. "Female, fair skin, navy hijab, …".
    var accessibilityDescription: String {
        var parts = [selected(.body).name, "\(selected(.skinTone).name.lowercased()) skin"]
        if coversHair {
            parts.append("\(selected(.headwearColor).name.lowercased()) \(selected(.hair).name.lowercased())")
        } else {
            parts.append("\(selected(.hairColor).name.lowercased()) \(selected(.hair).name.lowercased()) hair")
            if hasHat { parts.append(selected(.headwear).name.lowercased()) }
        }
        if body == .male, !hasHijab, facialHair != "none" { parts.append(selected(.facialHair).name.lowercased()) }
        parts.append("\(selected(.outfitColor).name.lowercased()) \(selected(.outfit).name.lowercased())")
        if selected(.jacket).id != "none" {
            parts.append("\(selected(.jacketColor).name.lowercased()) \(selected(.jacket).name.lowercased())")
        }
        if accessory != "none" { parts.append(selected(.accessory).name.lowercased()) }
        if body == .female, earrings != "none" { parts.append("\(selected(.earrings).name.lowercased()) earrings") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Sample data for SwiftUI previews

extension AvatarConfig {
    static let previewHijab = AvatarConfig(body: .female, skinTone: "medium", hair: "hijab",
                                           hairColor: "darkBrown", outfit: "hoodie", accessory: "round",
                                           outfitColor: "sky", headwearColor: "rose", earrings: "none")
    static let previewFemale = AvatarConfig(body: .female, skinTone: "light", hair: "curvy",
                                            hairColor: "auburn", outfit: "shirtVNeck", accessory: "none",
                                            outfitColor: "navy", earrings: "hoops", jacket: "denim",
                                            jacketColor: "denim")
    static let previewMale = AvatarConfig(body: .male, skinTone: "brown", hair: "shortCurly",
                                          hairColor: "black", outfit: "collarAndSweater", accessory: "prescription02",
                                          outfitColor: "mint", facialHair: "beardLight")
    static let previewNew = AvatarConfig()
}

extension UserModel {
    /// Preview user with a saved avatar and a few bought items.
    static let previewWithAvatar: UserModel = {
        var user = UserModel.preview
        user.avatar = .previewFemale
        user.ownedItems = ["avatar.outfit.blazerAndShirt", "avatar.hairColor.purple", "avatar.headwear.hat"]
        return user
    }()
}
