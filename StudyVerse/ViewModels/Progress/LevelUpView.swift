//
//  LevelUpView.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 26/12/2026.
//


//
//  LevelUpView.swift
//  StudyVerse
//
//  Owner: Fatima Hajeeh
//
//  Shown when XPService posts .studentLeveledUp.
//

import SwiftUI

struct LevelUpView: View {
    let level: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "star.circle.fill")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(AppTheme.coin)
                .accessibilityHidden(true)
            Text("Level Up!")
                .font(.largeTitle.bold())
            Text("You reached Level \(level)")
                .font(.title3)
            Text("+\(CoinSource.levelUp.defaultAmount) bonus coins")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
            Button("Continue") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .foregroundStyle(AppTheme.textPrimary)
        .padding(AppTheme.screenPadding)
        .presentationDetents([.medium])
        .presentationBackground(AppTheme.surface)
    }
}

#Preview { LevelUpView(level: 4) }