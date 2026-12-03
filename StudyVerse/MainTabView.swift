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

struct MainTabView: View {
    @State private var selection: StudyverseTab = .home
    @StateObject private var homeViewModel = StudentHomeViewModel()

    /// The logged-in user (passed down from RootView).
    let user: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    var body: some View {
        // All tabs stay alive, so switching keeps scroll position and data (no flash of zeros).
        ZStack {
            tab(.home) { StudentHomeView(viewModel: homeViewModel, onOpenPlan: { selection = .plan }) }
            tab(.courses) { CoursesTabView(user: user, onLoggedOut: onLoggedOut,
                                           onPasswordChanged: onPasswordChanged) }   // Dana
            tab(.chats) { CommunicationTab() }                                        // Malak
            tab(.plan) { StudyPlanView() }
        }
        .preferredColorScheme(.light)       // the design is light only
        // Navbar floats above the content on every tab.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FloatingTabBar(selection: $selection)
        }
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
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }
}

#Preview { MainTabView(user: .preview) }
