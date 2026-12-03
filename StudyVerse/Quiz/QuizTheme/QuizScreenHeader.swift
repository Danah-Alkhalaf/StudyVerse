//
//  QuizScreenHeader.swift
//  QuizTest
//
//  Created by Noori on 22/11/2026.
//

import SwiftUI

/// Back button on the left, title in the middle.
struct QuizScreenHeader: View {
    let title: String

    var body: some View {
        HStack {
            BackButton()
            Spacer()
            Text(title)
                .font(.system(size: 18, weight: .bold))
            Spacer()
            Color.clear.frame(width: 44, height: 44) // balances the back button
        }
    }
}
