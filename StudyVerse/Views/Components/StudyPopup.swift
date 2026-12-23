//
//  StudyPopup.swift
//  StudyVerse
//
//  Owner: Malak
//
//  The app's pop-up from the prototype (same as "Log out?" and "Delete this
//  plan?"): a white card in the middle of a dimmed screen with an icon tile,
//  a title, a message, a light Cancel button and a purple action button.
//
//  Usage:
//      .studyPopup(isPresented: $confirmBlock,
//                  icon: "nosign",
//                  title: "Block @sara?",
//                  message: "Your chat with them will be hidden…",
//                  actionTitle: "Block") { block() }
//
//  For a message with only an OK button, pass cancelTitle: nil.
//

import SwiftUI

extension View {
    func studyPopup(isPresented: Binding<Bool>,
                    icon: String? = nil,
                    title: String,
                    message: String,
                    actionTitle: String,
                    cancelTitle: String? = "Cancel",
                    action: @escaping () -> Void = {}) -> some View {
        modifier(StudyPopupModifier(isPresented: isPresented,
                                    content: StudyPopupContent(icon: icon, title: title, message: message,
                                                               actionTitle: actionTitle, cancelTitle: cancelTitle),
                                    action: action))
    }
}

struct StudyPopupContent {
    let icon: String?
    let title: String
    let message: String
    let actionTitle: String
    let cancelTitle: String?
}

/// Shows the pop-up over everything (navigation bar and navbar too), without
/// the usual slide-up animation, so it fades in like the prototype.
private struct StudyPopupModifier: ViewModifier {
    @Binding var isPresented: Bool
    let content: StudyPopupContent
    let action: () -> Void

    @State private var showsCover = false

    func body(content view: Content) -> some View {
        view
            .onChange(of: isPresented, initial: true) { _, newValue in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { showsCover = newValue }
            }
            .fullScreenCover(isPresented: $showsCover, onDismiss: { isPresented = false }) {
                StudyPopup(content: content) { confirmed in
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        showsCover = false
                        isPresented = false
                    }
                    if confirmed { action() }
                }
                .presentationBackground(.clear)
            }
    }
}

private struct StudyPopup: View {
    let content: StudyPopupContent
    /// true = the action button, false = Cancel / tapping outside.
    let close: (Bool) -> Void

    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black.opacity(isShown ? 0.35 : 0)
                .ignoresSafeArea()
                .onTapGesture { if content.cancelTitle != nil { finish(false) } }
                .accessibilityHidden(true)

            if isShown {
                card
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
            }
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { isShown = true }
        }
    }

    private var card: some View {
        VStack(spacing: 10) {
            if let icon = content.icon {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 56, height: 56)
                    .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityHidden(true)
                    .padding(.bottom, 4)
            }

            Text(content.title)
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text(content.message)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                if let cancelTitle = content.cancelTitle {
                    popupButton(cancelTitle, filled: false) { finish(false) }
                }
                popupButton(content.actionTitle, filled: true) { finish(true) }
            }
            .padding(.top, 8)
        }
        .padding(24)
        .frame(maxWidth: 340)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: AppTheme.primary.opacity(0.18), radius: 24, y: 10)
        .padding(.horizontal, 28)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func popupButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(filled ? Color.white : AppTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(filled ? AppTheme.primary : AppTheme.card,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func finish(_ confirmed: Bool) {
        withAnimation(reduceMotion ? nil : .easeIn(duration: 0.15)) { isShown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.15)) { close(confirmed) }
    }
}
