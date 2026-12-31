//
//  StudyverseLogoMark.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The StudyVerse logo (the mascot on its star) on a rounded tile whose
//  colours follow the app's theme: the tile uses the theme's card colours,
//  so it turns pink, mint, peach… with the rest of the app, and dark in
//  dark mode. The mascot itself always stays the same.
//
//  Image: Assets.xcassets → "StudyverseMascotLogo" (transparent PNG).
//

import SwiftUI

struct StudyverseLogoMark: View {
    var size: CGFloat = 44

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(
                LinearGradient(colors: [AppTheme.cardInner, AppTheme.card],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .strokeBorder(AppTheme.surface.opacity(0.8), lineWidth: max(1, size * 0.025))
            }
            .overlay {
                Image("StudyverseMascotLogo")
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.08)
            }
            .frame(width: size, height: size)
            .shadow(color: AppTheme.primary.opacity(0.15), radius: size * 0.12, y: size * 0.05)
            .accessibilityHidden(true)      // the "StudyVerse" title next to it says it
    }
}

#Preview {
    HStack(spacing: 20) {
        StudyverseLogoMark(size: 44)
        StudyverseLogoMark(size: 120)
    }
    .padding()
    .studyverseBackground()
}
