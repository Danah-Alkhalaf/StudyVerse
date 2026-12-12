//
//  GroupQuizView.swift
//  QuizTest
//
//  Created by Noori on 22/11/2026.
//

import SwiftUI

/// Where each button on the Group Quiz screens leads.
enum GroupQuizRoute: Hashable {
    case createGroup
    case joinGroup
    case lobby(GroupModel)
}

/// The Group Quiz home: create or join a group, and see open groups.
///
/// `showsHeader: false` when it sits inside another screen that already has its
/// own title and background (like the Courses tab's "Group Quiz" switch).
struct GroupQuizView: View {
    var showsHeader = true

    @EnvironmentObject private var store: GroupStore
    @State private var isRefreshing = false

    var body: some View {
        ZStack {
            if showsHeader {
                AppBackground()
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if showsHeader {
                        QuizScreenHeader(title: "Group Quiz")
                    }
                    introCard
                    actionButtons
                    groupsSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 110) // room for the navbar
            }
            .refreshable { await refresh() }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: GroupQuizRoute.self) { route in
            switch route {
            case .createGroup:
                QuizCreateGroupView()
            case .joinGroup:
                JoinGroupView()
            case .lobby(let group):
                LobbyView(groupID: group.id)
            }
        }
    }

    /// Pretend reload for now. Later this will fetch groups from the server.
    private func refresh() async {
        isRefreshing = true
        try? await Task.sleep(nanoseconds: 800_000_000)
        isRefreshing = false
    }

    // MARK: - Intro card
    private var introCard: some View {
        HStack(spacing: 14) {
            MascotImage(size: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text("Play with friends")
                    .font(.system(size: 20, weight: .bold))
                Text("Create a group and share the code, or join one with a code from a friend.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    // MARK: - Create / Join buttons
    private var actionButtons: some View {
        HStack(spacing: 12) {
            NavigationLink(value: GroupQuizRoute.createGroup) {
                Text("Create Group")
            }
            .buttonStyle(.primaryAction)

            NavigationLink(value: GroupQuizRoute.joinGroup) {
                Text("Join Group")
            }
            .buttonStyle(.secondaryAction)
        }
    }

    // MARK: - Available groups
    private var groupsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Available groups")
                    .font(.system(size: 20, weight: .bold))
                Spacer()
                if isRefreshing {
                    ProgressView().tint(Theme.indigo)
                }
            }
            .padding(.top, 6)

            if store.groups.isEmpty {
                EmptyGroupsCard(isLoading: isRefreshing) {
                    Task { await refresh() }
                }
            } else {
                ForEach(store.groups) { group in
                    GroupRow(group: group)
                }
            }
        }
    }
}

// MARK: - One group in the list
/// Your own group (or one you're already in) says "Open"; others say "Join" or "Full".
struct GroupRow: View {
    let group: GroupModel
    @EnvironmentObject private var player: PlayerStore

    private var isMine: Bool { group.memberNames.contains(player.name) }
    private var isBlocked: Bool { group.isFull && !isMine }

    private var buttonTitle: String {
        if isMine { return "Open" }
        return group.isFull ? "Full" : "Join"
    }

    var body: some View {
        HStack(spacing: 12) {
            QuizAvatarView(initials: group.initials)

            VStack(alignment: .leading, spacing: 2) {
                Text(group.name)
                    .font(.system(size: 16, weight: .semibold))
                Text("Host: \(group.hostName) · \(group.memberCount) / \(group.maxMembers) joined")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }

            Spacer(minLength: 8)

            NavigationLink(value: GroupQuizRoute.lobby(group)) {
                Text(buttonTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(isBlocked ? Theme.disabledText : Theme.indigo, in: Capsule())
            }
            .disabled(isBlocked)
            .accessibilityLabel(isBlocked ? "\(group.name) is full" : "\(buttonTitle) \(group.name)")
        }
        .card(padding: 12)
    }
}

// MARK: - Empty state ("No available groups")
struct EmptyGroupsCard: View {
    let isLoading: Bool
    let onRefresh: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "person.2.slash")
                .font(.system(size: 24, weight: .semibold))
                .frame(width: 60, height: 60)
                .background(Theme.mint, in: Circle())

            Text("No available groups")
                .font(.system(size: 18, weight: .bold))

            Text("None of your friends have an open group right now. Create one and share the code to get started.")
                .font(Theme.serif(15))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onRefresh) {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView().tint(Theme.indigo)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text("Refresh")
                }
                .font(.system(size: 15, weight: .semibold))
                .padding(.horizontal, 20)
                .frame(height: 44)
                .background(Theme.mint, in: Capsule())
            }
            .disabled(isLoading)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 12)
    }
}

// MARK: - Temporary screen until the real one is built
struct ComingSoonView: View {
    let title: String

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 12) {
                MascotImage(size: 100)
                Text(title).font(.title2.bold())
                Text("Coming next!").foregroundStyle(Theme.muted)
            }
            .foregroundStyle(Theme.indigo)
        }
    }
}

// MARK: - Previews
#Preview("With groups") {
    NavigationStack { GroupQuizView() }
        .environmentObject(GroupStore(groups: GroupModel.samples))
        .environmentObject(LibraryStore(quizzes: QuizModel.librarySamples))
        .environmentObject(PlayerStore(name: "Noor"))
}

#Preview("No groups") {
    NavigationStack { GroupQuizView() }
        .environmentObject(GroupStore())
        .environmentObject(LibraryStore())
        .environmentObject(PlayerStore())
}

#Preview("Inside another screen") {
    NavigationStack { GroupQuizView(showsHeader: false) }
        .environmentObject(GroupStore(groups: GroupModel.samples))
        .environmentObject(LibraryStore(quizzes: QuizModel.librarySamples))
        .environmentObject(PlayerStore(name: "Noor"))
}
