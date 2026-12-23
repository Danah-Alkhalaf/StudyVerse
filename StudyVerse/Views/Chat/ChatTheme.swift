import SwiftUI

/// Colours taken from the StudyVerse chat designs.
/// If the team makes a shared colour file later, swap these for those.
extension Color {
    static var svPurple: Color { AppTheme.primary }          // titles, buttons, my bubbles (#494381 / #8F87E8)
    static var svTeal: Color { AppTheme.card }               // chips, avatars, other people's bubbles (follows the accent)
    static var svTealLight: Color { AppTheme.cardInner }     // search bar, text field (follows the accent)
    static var svSheet: Color { Color(light: "#FAFCFF", dark: "#1C1D2A") }       // bottom sheets
    static var svSecondary: Color { Color(light: "#737894", dark: "#B4B2CC") }   // grey text (times, previews)
}

/// Standard avatar sizes — use these everywhere instead of numbers.
enum AvatarSize {
    static let tiny: CGFloat = 24      // chips, next to group messages
    static let small: CGFloat = 32     // conversation header
    static let medium: CGFloat = 44    // every list row (chats, students, members)
    static let large: CGFloat = 80     // profile screens and sheets
}

/// Standard text styles for the chat screens. They're based on Apple's text styles,
/// so they still grow with the user's text-size setting.
extension Font {
    static let svProfileName = Font.title2.bold()               // name on profile screens / sheets
    static let svDetails = Font.subheadline                     // line under a profile name
    static let svSectionTitle = Font.headline                   // "Suggested", "Members"
    static let svRowTitle = Font.headline                       // names in lists and headers
    static let svRowSubtitle = Font.subheadline                 // previews, full names
    static let svButton = Font.headline                         // big pill buttons
    static let svAction = Font.subheadline.weight(.semibold)    // chips, Leave / Report rows
    static let svMeta = Font.caption                            // times, member counts
    static let svMetaBold = Font.caption.weight(.semibold)      // sender names
    static let svBadge = Font.caption2.bold()                   // Tutor / Group Admin / unread
}
