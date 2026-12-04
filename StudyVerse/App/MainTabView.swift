//
//  MainTabView.swift
//  StudyVerse
//
//  Branch: feature/student-home-ui
//  Owner: Fatima Hajeeh
//
//  Hosts the 4 tabs and the floating pill navbar.
//  Courses = Dana's channels (tutor or student view by role),
//  Chats = Malak's Communication screens.
//

import SwiftUI
import UIKit
import Combine

struct MainTabView: View {
    @State private var selection: StudyverseTab = .home
    @StateObject private var homeViewModel = StudentHomeViewModel()
    /// Screens can hide the navbar (see FloatingTabBarVisibility.swift). Malak
    @State private var tabBarState = FloatingTabBarState()
    @State private var isKeyboardVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The logged-in user (passed down from RootView).
    let user: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    var body: some View {
        // All tabs stay alive, so switching keeps scroll position and data (no flash of zeros).
        ZStack {
            tab(.home) { StudentHomeView(viewModel: homeViewModel, onOpenPlan: { selection = .plan },
                                            onLoggedOut: onLoggedOut, onPasswordChanged: onPasswordChanged) }
            tab(.courses) { CoursesTabView(user: user, onLoggedOut: onLoggedOut,
                                           onPasswordChanged: onPasswordChanged) }   // Dana
            tab(.chats) { CommunicationTab() }                                        // Malak
            tab(.plan) { StudyPlanView() }
        }
        .preferredColorScheme(.light)       // the design is light only
        .environment(tabBarState)
        // Navbar floats above the content on every tab, except on screens that
        // hide it (e.g. inside a chat) and while the keyboard is open.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsTabBar {
                FloatingTabBar(selection: $selection)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: showsTabBar)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardVisible = false
        }
    }

    private var showsTabBar: Bool {
        !isKeyboardVisible && !tabBarState.isHidden(on: selection)
    }
}

/// Malak's chat list inside a navigation stack with the "new message" button.
private struct CommunicationTab: View {
    var body: some View {
        NavigationStack {
            ChatsListView()
                .navigationTitle("Communication")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    NavigationLink {
                        NewMessageView()
                    } label: {
                        Image(systemName: "plus.bubble")
                    }
                    .accessibilityLabel("New message")
                }
        }
        .studyverseBackground()
    }
}

private extension MainTabView {
    @ViewBuilder
    func tab<Content: View>(_ tab: StudyverseTab, @ViewBuilder content: () -> Content) -> some View {
        let isSelected = selection == tab
        content()
            .environment(\.floatingTabBarTab, tab)
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }
}

#Preview { MainTabView(user: .preview) }
