//
//  Theme.swift
//  QuizTest
//
//  Created by Noori on 22/11/2026.
//

import SwiftUI

// MARK: - Colors (StudyVerse palette)
extension Color {
    init(hex: UInt, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Theme {
    static var indigo: Color { AppTheme.primary }       // text, primary buttons (#494381 / #8F87E8)
    static var mint: Color { AppTheme.card }            // cards (follows the accent)
    static var sky: Color { AppTheme.avatarFill }       // avatars (follows the accent)
    static var yellow: Color { Color(hex: 0xFFF0AC) }   // coins, XP, hints (same in both modes)
    static var cardBorder: Color { Color(light: "#B9DCE0", dark: "#2E3A48") }
    static var muted: Color { Color(light: "#55526F", dark: "#B4B2CC") }           // secondary text
    static var error: Color { Color(light: "#B3261E", dark: "#FF8A80") }
    static var errorBackground: Color { Color(light: "#FDE7E4", dark: "#4A2523") }
    static var disabled: Color { Color(light: "#DCD9E6", dark: "#34334A") }
    static var disabledText: Color { Color(light: "#6E6A86", dark: "#9A97B0") }

    /// New York serif, for long text like instructions.
    static func serif(_ size: CGFloat) -> Font {
        .system(size: size, design: .serif)
    }
}

// MARK: - Screen background (white + mint glow at the top)
struct AppBackground: View {
    var body: some View {
        ZStack(alignment: .top) {
            Color(light: "#FFFFFF", dark: "#14151F")
            LinearGradient(
                colors: [Theme.mint.opacity(0.75), Theme.mint.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 240)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Card style
struct QuizCardStyle: ViewModifier {
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.mint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Theme.cardBorder, lineWidth: 1)
            )
            .shadow(color: Theme.indigo.opacity(0.08), radius: 9, y: 6)
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        modifier(QuizCardStyle(padding: padding))
    }
}

// MARK: - Buttons
struct AppButtonLabel: View {
    let configuration: ButtonStyleConfiguration
    let background: Color
    let foreground: Color
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .scaledFont(size: 17, weight: .semibold)        // grows with the phone's text size
            .foregroundStyle(isEnabled ? foreground : Theme.disabledText)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                isEnabled ? background : Theme.disabled,
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct AppButtonStyle: ButtonStyle {
    var background: Color
    var foreground: Color

    func makeBody(configuration: Configuration) -> some View {
        AppButtonLabel(configuration: configuration, background: background, foreground: foreground)
    }
}

extension ButtonStyle where Self == AppButtonStyle {
    /// Indigo button with white text (Create, Join, Start, Next…)
    static var primaryAction: AppButtonStyle {
        AppButtonStyle(background: Theme.indigo, foreground: .white)
    }

    /// Mint button with indigo text (Join Group, Copy, Share…)
    static var secondaryAction: AppButtonStyle {
        AppButtonStyle(background: Theme.mint, foreground: Theme.indigo)
    }

    /// Yellow button (Hint · 5 coins)
    static var hintAction: AppButtonStyle {
        AppButtonStyle(background: Theme.yellow, foreground: Theme.indigo)
    }
}

// MARK: - Back button (mint rounded square)
struct BackButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.indigo)
                .frame(width: 44, height: 44)
                .background(Theme.mint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.cardBorder, lineWidth: 1)
                )
        }
        .accessibilityLabel("Back")
    }
}

// MARK: - Avatar (initials in a circle)
struct QuizAvatarView: View {
    let initials: String
    var size: CGFloat = 44
    var color: Color = Theme.sky

    var body: some View {
        Text(initials)
            .font(.system(size: size * 0.32, weight: .bold))
            .foregroundStyle(Theme.indigo)
            .frame(width: size, height: size)
            .background(color, in: Circle())
    }
}

// MARK: - Preview of all the pieces
#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 16) {
            HStack {
                BackButton()
                Spacer()
                QuizAvatarView(initials: "NH", color: Theme.yellow)
            }
            Text("Play with friends")
                .font(.title2.bold())
                .foregroundStyle(Theme.indigo)
                .card()
            Button("Create Group") {}.buttonStyle(.primaryAction)
            Button("Join Group") {}.buttonStyle(.secondaryAction)
            Button("Hint · 5 coins") {}.buttonStyle(.hintAction)
            Button("Create") {}.buttonStyle(.primaryAction).disabled(true)
        }
        .padding(20)
    }
}
