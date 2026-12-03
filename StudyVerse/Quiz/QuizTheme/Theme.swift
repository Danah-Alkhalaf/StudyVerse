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
    static let indigo = Color(hex: 0x494381)          // text, primary buttons
    static let mint = Color(hex: 0xCDEAED)            // cards
    static let sky = Color(hex: 0xB8DEF1)             // avatars
    static let yellow = Color(hex: 0xFFF0AC)          // coins, XP, hints
    static let cardBorder = Color(hex: 0xB9DCE0)
    static let muted = Color(hex: 0x55526F)           // secondary text
    static let error = Color(hex: 0xB3261E)
    static let errorBackground = Color(hex: 0xFDE7E4)
    static let disabled = Color(hex: 0xDCD9E6)
    static let disabledText = Color(hex: 0x6E6A86)

    /// New York serif, for long text like instructions.
    static func serif(_ size: CGFloat) -> Font {
        .system(size: size, design: .serif)
    }
}

// MARK: - Screen background (white + mint glow at the top)
struct AppBackground: View {
    var body: some View {
        ZStack(alignment: .top) {
            Color.white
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
            .font(.system(size: 17, weight: .semibold))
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
