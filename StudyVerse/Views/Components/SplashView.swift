//
//  SplashView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  First screen when the app opens: the theme-coloured StudyVerse logo and name on the app's
//  background colours. RootView shows it while the saved login is restored
//  (at least about a second, so it doesn't just flash).
//

import SwiftUI

struct SplashView: View {
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 18) {
            Spacer()

            AppLogo(size: 150)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.85)
                .opacity(appeared ? 1 : 0)

            VStack(spacing: 6) {
                Text("StudyVerse")
                    .font(.largeTitle.bold())
                    .foregroundStyle(AppTheme.primary)
                Text("Learn together. Level up.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 8)

            Spacer()

            ProgressView()
                .tint(AppTheme.primary)
                .opacity(appeared ? 1 : 0)
                .padding(.bottom, 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .studyverseBackground()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("StudyVerse is loading")
        .onAppear {
            withAnimation(reduceMotion ? .easeIn(duration: 0.2) : .spring(response: 0.6, dampingFraction: 0.75)) {
                appeared = true
            }
        }
    }
}

#Preview { SplashView() }
