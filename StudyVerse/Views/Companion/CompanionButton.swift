//
//  CompanionButton.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 24/12/2026.
//


//
//  CompanionButton.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The user's pet floating above the navbar. Tap it to chat (CompanionChatView).
//  It bobs gently and shows a small "Ask me" tip until the user has chatted.
//
//  Screens about a PDF call .companionMaterial(title:text:) so the pet knows
//  what the user is studying.
//

import SwiftUI

struct CompanionButton: View {
    let companion: CompanionViewModel
    @AppStorage("studyverse.companionTipSeen") private var tipSeen = false
    @State private var bobs = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            if !tipSeen {
                Text(companion.screenMaterial == nil ? "Ask me!" : "Ask me about this PDF!")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AppTheme.surface, in: Capsule())
                    .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                    .transition(.opacity)
            }

            Button {
                tipSeen = true
                companion.isChatOpen = true
            } label: {
                PetView(pet: companion.pet, size: 64)
                    .background(
                        Circle()
                            .fill(AppTheme.surface)
                            .frame(width: 52, height: 52)
                            .offset(y: 6)
                            .shadow(color: AppTheme.primary.opacity(0.25), radius: 8, y: 3))
                    .offset(y: bobs ? -3 : 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Chat with \(companion.petName)")
            .accessibilityHint("Ask about StudyVerse or your materials")
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { bobs = true }
        }
        // Load the materials in the background, so the chat is ready when it opens.
        .task { await companion.loadLibrary() }
    }
}

// MARK: - Telling the pet about the PDF on screen

extension View {
    /// The pet companion answers questions about this material while the screen is open.
    func companionMaterial(title: String?, text: String?) -> some View {
        modifier(CompanionMaterialModifier(title: title, text: text))
    }
}

private struct CompanionMaterialModifier: ViewModifier {
    let title: String?
    let text: String?
    @Environment(CompanionViewModel.self) private var companion: CompanionViewModel?

    private var material: CompanionMaterial? {
        guard let title, let text,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return CompanionMaterial(title: title, text: text)
    }

    func body(content: Content) -> some View {
        content
            .onAppear { companion?.setScreenMaterial(material) }
            .onChange(of: material) { _, newValue in companion?.setScreenMaterial(newValue) }
            .onDisappear {
                if companion?.screenMaterial == material { companion?.setScreenMaterial(nil) }
            }
    }
}
