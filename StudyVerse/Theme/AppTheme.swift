//
//  AppTheme.swift
//  StudyVerse
//
//  Branch: feature/app-theme
//  Owner: Fatima Hajeeh
//
//  Single source of truth for colors and layout values.
//  Colors taken from the Figma spec; the ones marked (estimated) were read
//  from the screenshots, so swap in the exact hex if they look off.
//

import SwiftUI
import UIKit

extension Color {
    /// Usage: Color(hex: "#cdeaed")
    init(hex: String, opacity: Double = 1) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(.sRGB,
                  red:   Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue:  Double(value & 0xFF) / 255,
                  opacity: opacity)
    }
}

extension UIColor {
    /// Usage: UIColor(hex: "#cdeaed")
    convenience init(hex: String, alpha: CGFloat = 1) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(red:   CGFloat((value >> 16) & 0xFF) / 255,
                  green: CGFloat((value >> 8) & 0xFF) / 255,
                  blue:  CGFloat(value & 0xFF) / 255,
                  alpha: alpha)
    }
}

extension Color {
    /// Adaptive colour: picks the light or dark hex automatically.
    /// Usage: Color(light: "#494381", dark: "#6C64C9")
    init(light: String, dark: String, opacity: Double = 1) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light, alpha: CGFloat(opacity))
        })
    }
}

enum AppTheme {

    // MARK: Brand
    static var primary: Color    { Color(light: "#494381", dark: "#8F87E8") }   // indigo: buttons, titles, active states
    static var accent: Color     { Color(light: "#1F6B8A", dark: "#6FC3E0") }   // progress bars, +XP text

    // These follow the accent colour picked in Settings (AppAppearance.swift).
    static var card: Color       { AppAppearance.shared.accent.card }        // every main card uses this only
    static var cardInner: Color  { AppAppearance.shared.accent.cardInner }   // chips / inner tiles on a card
    static var navEnd: Color     { AppAppearance.shared.accent.card }
    static var avatarFill: Color { AppAppearance.shared.accent.card }        // initials avatars

    // MARK: Status (same in light and dark)
    static var coin: Color    { Color(hex: "#D99A1E") }
    static var streak: Color  { Color(hex: "#E8742A") }
    static var success: Color { Color(hex: "#2E9E6B") }
    static var error: Color   { Color(hex: "#E5484D") }

    // MARK: Text
    static var textPrimary: Color   { Color(light: "#494381", dark: "#E6E3FF") }
    static var textSecondary: Color { Color(light: "#57567A", dark: "#B4B2CC") }

    // MARK: Background
    static var backgroundBase: Color { Color(light: "#F3FAFB", dark: "#14151F") }   // soft near-white / near-black
    static var topGlow: Color        { AppAppearance.shared.accent.card.opacity(0.75) }
    /// White in light mode, dark grey in dark mode: text fields, tiles on cards,
    /// pop-ups and sheets that used to be hard-coded white.
    static var surface: Color        { Color(light: "#FFFFFF", dark: "#232433") }

    // MARK: Layout
    static let screenPadding: CGFloat = 24
    static let cardRadius: CGFloat = 24
    static let spacing: CGFloat = 16
    static let minTapSize: CGFloat = 44     // Apple HIG minimum touch target
}
