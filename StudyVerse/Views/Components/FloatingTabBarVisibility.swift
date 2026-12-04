//
//  FloatingTabBarVisibility.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Lets a screen hide the floating navbar while it's open, like WhatsApp
//  and iMessage do inside a conversation:
//
//      MyScreen().hidesFloatingTabBar()
//
//  MainTabView tells every screen which tab it lives in, and counts the
//  open screens that want the navbar hidden, separately for each tab. So a
//  conversation open in the Chats tab never hides the navbar on Home.
//

import SwiftUI
import Observation

@MainActor
@Observable
final class FloatingTabBarState {
    private var hiders: [StudyverseTab: Int] = [:]

    func isHidden(on tab: StudyverseTab) -> Bool {
        (hiders[tab] ?? 0) > 0
    }

    fileprivate func add(_ tab: StudyverseTab) {
        hiders[tab, default: 0] += 1
    }

    fileprivate func remove(_ tab: StudyverseTab) {
        hiders[tab] = max((hiders[tab] ?? 0) - 1, 0)
    }
}

extension EnvironmentValues {
    /// The tab a screen is shown in (set by MainTabView).
    @Entry var floatingTabBarTab: StudyverseTab? = nil
}

private struct HidesFloatingTabBar: ViewModifier {
    @Environment(FloatingTabBarState.self) private var state: FloatingTabBarState?
    @Environment(\.floatingTabBarTab) private var tab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isCounted = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !isCounted, let state, let tab else { return }
                isCounted = true
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { state.add(tab) }
            }
            .onDisappear {
                guard isCounted, let state, let tab else { return }
                isCounted = false
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { state.remove(tab) }
            }
    }
}

extension View {
    /// Hides the floating navbar while this screen is open.
    func hidesFloatingTabBar() -> some View {
        modifier(HidesFloatingTabBar())
    }
}
