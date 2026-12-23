//
//  AppAppearance.swift
//  StudyVerse
//
//  Branch: Settings-View
//  Owner: Maira Zaman
//
//  The app-wide theme (Light / Dark / System) and accent colour.
//  SettingsView changes it; the app's root view applies it with ONE line:
//
//      WindowGroup { RootView().studyverseAppearance() }
//
//  It is also saved on the phone (UserDefaults), so the right theme shows
//  immediately on launch, before Firestore has loaded.
//

import SwiftUI
import Observation

// MARK: - Accent colour options

/// Stored in users/{uid}.settings.accentColor as the rawValue.
/// New accounts get "teal". "default" (what older accounts got) and the old values
/// (purple, blue, green, orange) mean teal.
/// The accent only changes the pastel cards; buttons and titles stay primary.
enum AccentOption: String, CaseIterable, Identifiable {
    case teal, lavender, pink, mint, peach, sky

    var id: String { rawValue }

    /// Main card colour (also nav bar end, avatar fill and top glow).
    var card: Color {
        switch self {
        case .teal:     return Color(light: "#CDEAED", dark: "#1E3A3E")
        case .lavender: return Color(light: "#DDD7F7", dark: "#2C2842")
        case .pink:     return Color(light: "#F7CDE0", dark: "#3E2535")
        case .mint:     return Color(light: "#D4F0DF", dark: "#1F3A2D")
        case .peach:    return Color(light: "#FBE2CF", dark: "#3F2E23")
        case .sky:      return Color(light: "#D0E5F7", dark: "#1F2F41")
        }
    }

    /// Chips / inner tiles on a card.
    var cardInner: Color {
        switch self {
        case .teal:     return Color(light: "#EAF6F7", dark: "#27474C")
        case .lavender: return Color(light: "#EEEBFB", dark: "#383352")
        case .pink:     return Color(light: "#FBE6EF", dark: "#4C2F42")
        case .mint:     return Color(light: "#EAF8EF", dark: "#284838")
        case .peach:    return Color(light: "#FDF0E7", dark: "#4D3A2D")
        case .sky:      return Color(light: "#E8F2FB", dark: "#293B50")
        }
    }

    /// Swatch shown in Settings.
    var color: Color { card }

    var name: String { rawValue.capitalized }

    /// Turns the saved string back into an option ("default" or unknown -> teal).
    init(saved: String) {
        self = AccentOption(rawValue: saved) ?? .teal
    }
}

// MARK: - Shared appearance

@MainActor
@Observable
final class AppAppearance {
    static let shared = AppAppearance()

    var theme: UserSettings.Theme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: Keys.theme) }
    }
    var accent: AccentOption {
        didSet { UserDefaults.standard.set(accent.rawValue, forKey: Keys.accent) }
    }

    /// nil = follow the iPhone's own setting (System).
    var colorScheme: ColorScheme? {
        switch theme {
        case .light:  return .light
        case .dark:   return .dark
        case .system: return nil
        }
    }

    private enum Keys {
        static let theme = "studyverse.theme"
        static let accent = "studyverse.accent"
    }

    private init() {
        let defaults = UserDefaults.standard
        theme = UserSettings.Theme(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .light
        accent = AccentOption(saved: defaults.string(forKey: Keys.accent) ?? "")
    }

    /// Light + Teal: used by every logged-out screen (WelcomeView and the auth
    /// screens) and set on log out, so a user's own theme shows only once they
    /// log in. Also saved on the phone, so the next launch starts in Light too.
    func resetToDefault() {
        theme = .light
        accent = .teal
    }

    /// Call after loading a user (log in, profile load) so the app matches
    /// what they saved on any device. Accounts saved before settings version 2
    /// are moved to Light + Teal once, and that is saved (SettingsService).
    /// Returns the settings that were applied.
    @discardableResult
    func apply(_ settings: UserSettings) -> UserSettings {
        var settings = settings
        if let upgraded = settings.upgraded {
            settings = upgraded
            // If this fails the account is still version 1, so it is tried again next load.
            Task { try? await SettingsService.shared.save(upgraded) }
        }
        theme = settings.theme
        accent = AccentOption(saved: settings.accentColor)
        return settings
    }
}

// MARK: - Root modifier

private struct StudyverseAppearanceModifier: ViewModifier {
    @State private var appearance = AppAppearance.shared

    func body(content: Content) -> some View {
        content
            .preferredColorScheme(appearance.colorScheme)
            .tint(AppTheme.primary)
    }
}

extension View {
    /// Apply once, on the app's root view.
    func studyverseAppearance() -> some View { modifier(StudyverseAppearanceModifier()) }
}
