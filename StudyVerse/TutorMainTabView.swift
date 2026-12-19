//
//  TutorMainTabView.swift
//  StudyVerse
//
//  Branch: feature/tutor-home
//  Owner: Fatima Hajeeh (tabs, home)  ·  Dana Alkhalaf (wiring Chats and Channels)
//
//  The tutor's 3 tabs and the floating pill navbar:
//    Home      Fatima's TutorHomeView
//    Chats     Malak's chats (same CommunicationTab students use)
//    Channels  Dana's channels, materials, AI generation and quizzes
//  RootView shows this for tutors and MainTabView for students.
//

import SwiftUI
import UIKit

struct TutorMainTabView: View {
    let user: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    @State private var selection: TutorTab = .home
    @StateObject private var homeViewModel = TutorHomeViewModel()
    /// Lets screens hide the navbar with .hidesFloatingTabBar() (chats, quiz, generated material…).
    @State private var tabBarState = FloatingTabBarState()
    @State private var isKeyboardVisible = false
    /// Tabs are built the first time they're opened, so at launch only Home loads.
    @State private var openedTabs: Set<TutorTab> = [.home]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // All tabs stay alive, so switching keeps scroll position and data.
        ZStack {
            tab(.home) { TutorHomeView(viewModel: homeViewModel, onOpenChats: { selection = .chats },
                                       user: user, onLoggedOut: onLoggedOut,
                                       onPasswordChanged: onPasswordChanged) }
            tab(.chats) { CommunicationTab(user: user) }
            tab(.channels) { TutorCoursesView(tutor: user, onLoggedOut: onLoggedOut,
                                              onPasswordChanged: onPasswordChanged) }
        }
        .preferredColorScheme(.light)
        .environment(tabBarState)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsTabBar {
                TutorFloatingTabBar(selection: $selection)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: showsTabBar)
        .onChange(of: selection) { _, newTab in openedTabs.insert(newTab) }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardVisible = false
        }
    }

    private var showsTabBar: Bool {
        !isKeyboardVisible && !tabBarState.isHidden(on: selection.sharedTab)
    }

    @ViewBuilder
    private func tab<Content: View>(_ tab: TutorTab, @ViewBuilder content: () -> Content) -> some View {
        let isSelected = selection == tab
        Group {
            if openedTabs.contains(tab) {
                content()
            } else {
                Color.clear      // not opened yet: nothing loads in the background
            }
        }
            .environment(\.floatingTabBarTab, tab.sharedTab)
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }
}

private extension TutorTab {
    /// The matching student tab, so .hidesFloatingTabBar() works on tutor screens too.
    var sharedTab: StudyverseTab {
        switch self {
        case .home:     return .home
        case .chats:    return .chats
        case .channels: return .courses
        }
    }
}

#Preview { TutorMainTabView(user: .preview) }
