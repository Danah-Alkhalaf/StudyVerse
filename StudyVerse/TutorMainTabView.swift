//
//  TutorMainTabView.swift
//  StudyVerse
//
//  Branch: feature/tutor-home
//  Owner: Fatima Hajeeh
//
//  Hosts the 3 tutor tabs and the floating pill navbar.
//  Chats and Channels are placeholders until Malak's and Dana's screens merge.
//  Maira's login should show this view when the signed-in user's role is "tutor"
//  and MainTabView when it is "student".
//

import SwiftUI

struct TutorMainTabView: View {
    @State private var selection: TutorTab = .home
    @StateObject private var homeViewModel = TutorHomeViewModel()

    var body: some View {
        // All tabs stay alive, so switching keeps scroll position and data.
        ZStack {
            tab(.home) { TutorHomeView(viewModel: homeViewModel, onOpenChats: { selection = .chats }) }
            tab(.chats) { TutorPlaceholderScreen(title: "Chats") }          // Malak
            tab(.channels) { TutorPlaceholderScreen(title: "Channels") }    // Dana
        }
        .preferredColorScheme(.light)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TutorFloatingTabBar(selection: $selection)
        }
    }

    @ViewBuilder
    private func tab<Content: View>(_ tab: TutorTab, @ViewBuilder content: () -> Content) -> some View {
        let isSelected = selection == tab
        content()
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }
}

private struct TutorPlaceholderScreen: View {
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

#Preview { TutorMainTabView() }
