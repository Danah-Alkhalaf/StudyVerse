//
//  UserModel.swift
//  StudyVerse
//
//  Branch: User-Model
//  Owner: Maira Zaman
//
//  Firestore path: users/{uid}
//  Username index: usernames/{username}  ->  UsernameRecord
//
//  NOTE on coins / XP / level:
//  Fatima's ProgressModel already stores them in users/{uid}/progress/summary
//  (XPData + CoinsData). To avoid two copies that can disagree, this model
//  does NOT repeat them. Read coins/XP from ProgressModel instead.
//

import Foundation
import FirebaseFirestore
import Combine

// MARK: - Role & Status

enum UserRole: String, Codable, CaseIterable {
    case student
    case tutor
    case admin
}

/// Students start "active". Tutors start "pending" until an admin
/// (Amnah's TutorApprovalView) sets "approved" or "rejected".
enum AccountStatus: String, Codable {
    case active
    case pending
    case approved
    case rejected
    case suspended

    /// Starting status for a brand new account.
    static func initial(for role: UserRole) -> AccountStatus {
        role == .tutor ? .pending : .active
    }

    /// True when the user is allowed past the login screen.
    var canLogIn: Bool { self == .active || self == .approved }
}

// MARK: - Avatar

/// Avatar ids come from AvatarCatalog. "default" means "use the catalog
/// default for this body" (female: long hair, male: short hair).
struct AvatarConfig: Codable, Equatable {
    enum Body: String, Codable { case female, male }

    var body: Body = .female
    var skinTone: String = "default"
    var hair: String = "default"          // hair style, "hijab" or "turban"
    var hairColor: String = "default"
    var outfit: String = "default"
    var accessory: String = "none"        // glasses / sunglasses
    // Added with Avatar-Customization. Older documents without these keys
    // still decode (see init(from:) below).
    var outfitColor: String = "default"
    var headwear: String = "none"         // hats
    var headwearColor: String = "default" // hijab / turban / hat color
    var facialHair: String = "none"       // male only
    var earrings: String = "default"      // female only (default: studs)
    var eyes: String = "friendly"         // face (see AvatarCatalog.facePresets)
    var eyebrows: String = "friendly"
    var mouth: String = "friendly"
    var jacket: String = "none"           // worn over the outfit
    var jacketColor: String = "default"
    var background: String = "default"    // circle behind the avatar
}

extension AvatarConfig {
    /// Missing keys fall back to the defaults, so avatars saved before a
    /// field existed keep working.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AvatarConfig()
        body          = try c.decodeIfPresent(Body.self, forKey: .body) ?? d.body
        skinTone      = try c.decodeIfPresent(String.self, forKey: .skinTone) ?? d.skinTone
        hair          = try c.decodeIfPresent(String.self, forKey: .hair) ?? d.hair
        hairColor     = try c.decodeIfPresent(String.self, forKey: .hairColor) ?? d.hairColor
        outfit        = try c.decodeIfPresent(String.self, forKey: .outfit) ?? d.outfit
        accessory     = try c.decodeIfPresent(String.self, forKey: .accessory) ?? d.accessory
        outfitColor   = try c.decodeIfPresent(String.self, forKey: .outfitColor) ?? d.outfitColor
        headwear      = try c.decodeIfPresent(String.self, forKey: .headwear) ?? d.headwear
        headwearColor = try c.decodeIfPresent(String.self, forKey: .headwearColor) ?? d.headwearColor
        facialHair    = try c.decodeIfPresent(String.self, forKey: .facialHair) ?? d.facialHair
        earrings      = try c.decodeIfPresent(String.self, forKey: .earrings) ?? d.earrings
        eyes          = try c.decodeIfPresent(String.self, forKey: .eyes) ?? d.eyes
        eyebrows      = try c.decodeIfPresent(String.self, forKey: .eyebrows) ?? d.eyebrows
        mouth         = try c.decodeIfPresent(String.self, forKey: .mouth) ?? d.mouth
        jacket        = try c.decodeIfPresent(String.self, forKey: .jacket) ?? d.jacket
        jacketColor   = try c.decodeIfPresent(String.self, forKey: .jacketColor) ?? d.jacketColor
        background    = try c.decodeIfPresent(String.self, forKey: .background) ?? d.background
    }
}

// MARK: - Pet

struct PetConfig: Codable, Equatable {
    var name: String = "Pet"
    var type: String = "alien"          // StudyVerse mascot is the default pet
    var color: String = "blue"            // round background behind the pet
    var collar: String = "none"
    var hat: String = "none"
}

// Older user documents have no "color" field, so every field falls back to
// its default when missing. (In an extension so the memberwise init stays.)
extension PetConfig {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PetConfig()
        name   = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
        type   = try c.decodeIfPresent(String.self, forKey: .type) ?? d.type
        color  = try c.decodeIfPresent(String.self, forKey: .color) ?? d.color
        collar = try c.decodeIfPresent(String.self, forKey: .collar) ?? d.collar
        hat    = try c.decodeIfPresent(String.self, forKey: .hat) ?? d.hat
    }
}

// MARK: - Settings

struct UserSettings: Codable, Equatable {
    enum Theme: String, Codable { case light, dark }

    /// 2 = Light + Teal became the defaults. Accounts saved before that have no
    /// settingsVersion field (read as 1) and are upgraded once (see `upgraded`).
    static let currentVersion = 2

    var theme: Theme = .light
    var accentColor: String = "teal"
    var notifications: Bool = true
    var volume: Double = 0.8              // only on (> 0) / off (0): see notificationSound
    var settingsVersion: Int = UserSettings.currentVersion

    /// Settings -> "Notification sound". Kept in the existing `volume` field, so
    /// accounts already saved (and older app versions) keep working.
    var notificationSound: Bool {
        get { volume > 0 }
        set { volume = newValue ? 0.8 : 0 }
    }

    /// For an account saved before version 2: the same settings with Light + Teal
    /// and the current version, to save once. nil when nothing needs to change, so
    /// what a version-2 user chose is kept.
    var upgraded: UserSettings? {
        guard settingsVersion < Self.currentVersion else { return nil }
        var copy = self
        copy.theme = .light
        copy.accentColor = AccentOption.teal.rawValue
        copy.settingsVersion = Self.currentVersion
        return copy
    }
}

// Reads settingsVersion as 1 when it is missing (accounts saved before it existed).
// (In an extension so the memberwise init stays.)
extension UserSettings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // "system" was removed: a saved "system" (or anything unknown) is Light.
        theme           = Theme(rawValue: try c.decode(String.self, forKey: .theme)) ?? .light
        accentColor     = try c.decode(String.self, forKey: .accentColor)
        notifications   = try c.decode(Bool.self, forKey: .notifications)
        volume          = try c.decode(Double.self, forKey: .volume)
        settingsVersion = try c.decodeIfPresent(Int.self, forKey: .settingsVersion) ?? 1
    }
}

// MARK: - UserModel

struct UserModel: Identifiable, Codable, Equatable {
    @DocumentID var id: String?          // = Firebase Auth uid
    var fullName: String
    var username: String                 // always saved in lowercase
    var email: String
    var role: UserRole
    var status: AccountStatus
    var avatar: AvatarConfig = AvatarConfig()
    var pet: PetConfig = PetConfig()
    var ownedItems: [String] = []        // shop item ids
    var settings: UserSettings = UserSettings()
    var institution: String = UserModel.defaultInstitution   // shown on public profiles
    @ServerTimestamp var createdAt: Date? // Firestore fills this in when saved

    /// Builds a brand new user for sign up.
    static func new(fullName: String, username: String, email: String, role: UserRole) -> UserModel {
        UserModel(fullName: fullName,
                  username: username.lowercased(),
                  email: email.lowercased(),
                  role: role,
                  status: AccountStatus.initial(for: role))
    }

    // Firestore field names (agreed in the project spec, do not rename alone)
    enum CodingKeys: String, CodingKey {
        case id, fullName, username, email, role, status
        case avatar, pet, ownedItems, settings, createdAt
        case institution
    }

    static let defaultInstitution = "Bahrain Polytechnic"
}

extension UserModel {
    /// Same as the synthesized decoding, except that a missing "institution"
    /// (users created before it existed) falls back to the default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        _id         = try c.decode(DocumentID<String>.self, forKey: .id)
        fullName    = try c.decode(String.self, forKey: .fullName)
        username    = try c.decode(String.self, forKey: .username)
        email       = try c.decode(String.self, forKey: .email)
        role        = try c.decode(UserRole.self, forKey: .role)
        status      = try c.decode(AccountStatus.self, forKey: .status)
        avatar      = try c.decode(AvatarConfig.self, forKey: .avatar)
        pet         = try c.decode(PetConfig.self, forKey: .pet)
        ownedItems  = try c.decode([String].self, forKey: .ownedItems)
        settings    = try c.decode(UserSettings.self, forKey: .settings)
        institution = try c.decodeIfPresent(String.self, forKey: .institution) ?? Self.defaultInstitution
        _createdAt  = try c.decode(ServerTimestamp<Date>.self, forKey: .createdAt)
    }
}

// MARK: - Username record (usernames/{username})

/// One document per username, so we can check if a name is taken and
/// find the email when someone logs in with their username.
struct UsernameRecord: Codable {
    var uid: String
    var email: String
}

// MARK: - Sample data for SwiftUI previews

extension UserModel {
    static let preview = UserModel(
        id: "preview-user",
        fullName: "Maira Zaman",
        username: "maira",
        email: "maira@example.com",
        role: .student,
        status: .active
    )
}
