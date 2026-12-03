import SwiftUI
import UIKit

// Colours, fonts and sizes for the admin screens (values from our Figma file).
// Figma only has light mode, so the dark values are my own picks with good contrast.
enum AdminTheme {

    // MARK: - Brand colours

    static let indigo = Color(adminLight: 0x4A447D, dark: 0xB9B3F0)
    static let aqua = Color(adminLight: 0xD5E9EC, dark: 0x1F3035)
    static let blue = Color(adminLight: 0xC3DDEF, dark: 0x2D4650)
    static let yellow = Color(adminLight: 0xFAF0B5, dark: 0x5A4E1C)
    static let cream = Color(adminLight: 0xF7F5E9, dark: 0x2B2A22)
    static let white = Color(adminLight: 0xFFFFFF, dark: 0x000000)

    // MARK: - Colour roles used by the screens

    static let primary = indigo
    static let onPrimary = Color(adminLight: 0xFFFFFF, dark: 0x1C1A33)
    static let card = aqua
    static let cardHighlight = cream
    static let chip = blue
    static let warning = yellow
    static let selectedSegment = Color(adminLight: 0xFFFFFF, dark: 0x3A4A66)
    static let text = indigo
    // Figma uses indigo with lower opacity for secondary text, chart bars and dividers
    static let secondaryText = Color(adminLight: 0x4A447D, dark: 0xB9B3F0, alpha: 0.70)
    static let muted = Color(adminLight: 0x4A447D, dark: 0xB9B3F0, alpha: 0.30)
    static let divider = Color(adminLight: 0x4A447D, dark: 0xB9B3F0, alpha: 0.15)
    static let backgroundTop = aqua
    static let backgroundBottom = white

    // MARK: - Corner radii

    static let cornerRadius: CGFloat = 20
    static let tagRadius: CGFloat = 10
    static let actionRadius: CGFloat = 11
    static let smallCardRadius: CGFloat = 12
    static let segmentRadius: CGFloat = 17
    static let navbarRadius: CGFloat = 35
    static let navItemRadius: CGFloat = 29
    static let barRadius: CGFloat = 8
    static let badgeRadius: CGFloat = 9

    // MARK: - Sizes

    // stops the layout from stretching too wide on iPad
    static let maxContentWidth: CGFloat = 700
    static let screenPadding: CGFloat = 16
    static let controlHeight: CGFloat = 40
    static let avatarSize: CGFloat = 44
    static let mascotSize: CGFloat = 49
    static let navbarHeight: CGFloat = 70

    // aqua at the top fading to white
    static var screenGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: aqua, location: 0),
                .init(color: white, location: 0.20),
                .init(color: white, location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // navbar shadow
    static let shadowColor = Color(adminLight: 0x4A447D, dark: 0x000000, alpha: 0.18)
    static let shadowRadius: CGFloat = 10 // about half of the Figma blur (20)
    static let shadowY: CGFloat = 6
}

// The Figma text sizes are the same as the iOS text styles, so I used those.
// This way the text still scales with Dynamic Type.
enum AdminFont {
    static var largeTitle: Font { .system(.largeTitle, weight: .bold) }
    static var title2: Font { .system(.title2, weight: .bold) }
    static var headline: Font { .system(.headline, weight: .bold) }
    static var body: Font { .system(.body, weight: .regular) }
    static var status: Font { .system(.body, weight: .semibold) }
    static var subheadline: Font { .system(.subheadline, weight: .regular) }
    static var subheadlineSemibold: Font { .system(.subheadline, weight: .semibold) }
    static var subheadlineBold: Font { .system(.subheadline, weight: .bold) }
    static var footnote: Font { .system(.footnote, weight: .regular) }
    static var footnoteSemibold: Font { .system(.footnote, weight: .semibold) }
    static var caption: Font { .system(.caption, weight: .semibold) }
    static var tabLabel: Font { .system(.caption2, weight: .medium) }
    static var tabLabelActive: Font { .system(.caption2, weight: .bold) }
}

extension Color {
    // picks the light or dark colour automatically
    init(adminLight light: UInt32, dark: UInt32, alpha: Double = 1) {
        self.init(uiColor: UIColor { traits in
            UIColor(adminHex: traits.userInterfaceStyle == .dark ? dark : light, alpha: alpha)
        })
    }
}

extension UIColor {
    convenience init(adminHex hex: UInt32, alpha: Double = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: CGFloat(alpha)
        )
    }
}

// MARK: - View helpers

extension View {
    func adminBackground() -> some View {
        background(AdminTheme.screenGradient.ignoresSafeArea())
    }

    // highlighted = the expanded card (cream with an indigo border)
    func adminCard(highlighted: Bool = false) -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                highlighted ? AdminTheme.cardHighlight : AdminTheme.card,
                in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
            )
            .overlay {
                if highlighted {
                    RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
                        .strokeBorder(AdminTheme.primary, lineWidth: 1.5)
                }
            }
    }

    // keeps the content centred and not too wide on iPad
    func adminContentWidth() -> some View {
        padding(.horizontal, AdminTheme.screenPadding)
            .padding(.bottom, 24)
            .frame(maxWidth: AdminTheme.maxContentWidth)
            .frame(maxWidth: .infinity)
    }

    func adminFloatingShadow() -> some View {
        shadow(color: AdminTheme.shadowColor, radius: AdminTheme.shadowRadius, x: 0, y: AdminTheme.shadowY)
    }
}

// MARK: - Date and text helpers

extension Date {
    // "Oct 17"
    var adminShortDate: String {
        formatted(.dateTime.month(.abbreviated).day())
    }

    // "Oct 17, 2026"
    var adminLongDate: String {
        formatted(.dateTime.month(.abbreviated).day().year())
    }

    // "Today, 3:42 PM", "Yesterday" or "Oct 17"
    var adminRelative: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(self) {
            return "Today, " + formatted(date: .omitted, time: .shortened)
        }
        if calendar.isDateInYesterday(self) {
            return "Yesterday"
        }
        return adminShortDate
    }

    // "2h ago", "1d ago"
    var adminAgo: String {
        let hours = Int(Date.now.timeIntervalSince(self) / 3_600)
        if hours < 1 { return "Just now" }
        if hours < 24 { return "\(hours)h ago" }
        return "\(hours / 24)d ago"
    }

    static func adminDaysAgo(_ days: Double, hours: Double = 0) -> Date {
        Date.now.addingTimeInterval(-(days * 86_400 + hours * 3_600))
    }
}

extension String {
    // "Maya Khalil" -> "MK"
    var adminInitials: String {
        split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
    }
}
