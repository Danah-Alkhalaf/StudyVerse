//
//  SelectionControls.swift
//  StudyVerse
//
//  Branch: feature/study-plan
//  Owner: Fatima Hajeeh
//
//  Rounded chip (15 min, Summary...) and round number/day button (1-7, M-S).
//

import SwiftUI
import Combine

struct OptionChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(isSelected ? Color.white : AppTheme.primary)
                .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                .background(isSelected ? AppTheme.primary : AppTheme.card,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

struct OptionCircle: View {
    let title: String
    let accessibilityName: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? Color.white : AppTheme.primary)
                .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                .background(isSelected ? AppTheme.primary : AppTheme.card, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityName)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
