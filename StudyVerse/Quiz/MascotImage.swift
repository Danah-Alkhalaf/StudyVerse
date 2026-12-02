//
//  MascotImage.swift
//  QuizTest
//
//  Created by Noori on 22/11/2026.
//

import SwiftUI
import UIKit

/// The StudyVerse mascot. Shows a placeholder if the "Mascot" image isn't in Assets yet.
struct MascotImage: View {
    var size: CGFloat = 84

    var body: some View {
        Group {
            if UIImage(named: "Mascot") != nil {
                Image("Mascot")
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "sparkles")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(Theme.indigo)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.sky)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        .accessibilityHidden(true)
    }
}
