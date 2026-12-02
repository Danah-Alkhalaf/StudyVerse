//
//  MainTabView.swift
//  StudyVerse
//
//  Branch: feature/student-home-ui
//  Owner: Fatima Hajeeh
//
//  Hosts the 4 student tabs and the floating pill navbar.
//  Courses and Chats are placeholders until Dana's and Malak's screens merge.
//

import SwiftUI

struct MainTabView: View {
    @State private var selection: StudyverseTab = .home
    @StateObject private var homeViewModel = StudentHomeViewModel()

    var body: some View {
        // All tabs stay alive, so switching keeps scroll position and data (no flash of zeros).
        ZStack {
            tab(.home) { StudentHomeView(viewModel: homeViewModel, onOpenPlan: { selection = .plan }) }
            tab(.courses) { PlaceholderScreen(title: "Courses") }      // Dana
            tab(.chats) { PlaceholderScreen(title: "Chats") }          // Malak
            tab(.plan) { StudyPlanView() }
        }
        .preferredColorScheme(.light)       // the design is light only
        // Navbar floats above the content on every tab.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FloatingTabBar(selection: $selection)
        }
    }
}

private struct PlaceholderScreen: View {
    let title: String
    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: title)
            Spacer()
            EmptyStateCard(systemImage: "hammer", title: "Coming soon",
                           message: "This screen is being built by a teammate.")
                .padding(.horizontal, AppTheme.screenPadding)
            Spacer()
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

#Preview { MainTabView() }
