//
//  GroupQuizView.swift
//  StudyVerse
//
//  Created by Noori on 22/11/2026.
//

import SwiftUI

/// Where each button on the Group Quiz screens leads.
enum GroupQuizRoute: Hashable {
    case createGroup
    case joinGroup
    case lobby(UUID)          // group id
    case history
}

/// The Group Quiz home: create or join a group, and see the groups you're in (live).
///
/// `showsHeader: false` when it sits inside another screen that already has its
/// own title and background (like the Courses tab's "Group Quiz" switch).
struct GroupQuizView: View {
    var showsHeader = true

    @EnvironmentObject private var store: GroupStore
    @Environment(\.quizHistory) private var history
    @State private var isRefreshing = false

    private var isBusy: Bool { isRefreshing || store.isLoading }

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
                    if history != nil {
                        historyButton
                    }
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
            case .lobby(let groupID):
                LobbyView(groupID: groupID)
            case .history:
                if let history {
                    QuizHistoryView(history: history)
                }
            }
        }
    }

    /// The list is already live; this just reads it again once.
    private func refresh() async {
        isRefreshing = true
        await store.refresh()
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

    // MARK: - Quiz history
    private var historyButton: some View {
        NavigationLink(value: GroupQuizRoute.history) {
            HStack(spacing: 12) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .background(Theme.sky, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Quiz history")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Every group and channel quiz you've finished")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .card(padding: 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Your groups
    private var groupsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Your groups")
                    .font(.system(size: 20, weight: .bold))
                Spacer()
                if isBusy {
                    ProgressView().tint(Theme.indigo)
                }
            }
            .padding(.top, 6)

            if let message = store.errorMessage {
                Label(message, systemImage: "exclamationmark.circle")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.error)
            }

            if store.groups.isEmpty {
                EmptyGroupsCard(isLoading: isBusy) {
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
/// Waiting groups say "Open". Started ones say "Play" (or "Results" once you finished).
/// The ••• menu lets the host delete the group, or a member leave it.
struct GroupRow: View {
    let group: GroupModel
    @EnvironmentObject private var store: GroupStore
    @State private var confirmRemove = false

    private var isHost: Bool { store.isHost(of: group) }

    private var buttonTitle: String {
        guard group.hasStarted else { return "Open" }
        return store.myResult(in: group.id) == nil ? "Play" : "Results"
    }

    private var detail: String {
        var status = group.hasStarted ? "Started" : "\(group.memberCount) / \(group.maxMembers) joined"
        if group.currentRound > 1 { status = "Round \(group.currentRound) · " + status }
        if group.liveMode { status = "Live · " + status }
        return isHost ? "You're the host · \(status)" : "Host: \(group.hostName) · \(status)"
    }

    var body: some View {
        HStack(spacing: 12) {
            QuizAvatarView(initials: group.initials)

            VStack(alignment: .leading, spacing: 2) {
                Text(group.name)
                    .font(.system(size: 16, weight: .semibold))
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            NavigationLink(value: GroupQuizRoute.lobby(group.id)) {
                Text(buttonTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(Theme.indigo, in: Capsule())
            }
            .accessibilityLabel("\(buttonTitle) \(group.name)")

            Menu {
                Button(role: .destructive) {
                    confirmRemove = true
                } label: {
                    Label(isHost ? "Delete group" : "Leave group",
                          systemImage: isHost ? "trash" : "rectangle.portrait.and.arrow.right")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .frame(width: 32, height: 36)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More options for \(group.name)")
        }
        .card(padding: 12)
        .onAppear {
            // So "Play" / "Results" is right for groups that already started.
            if group.hasStarted { store.listenToResults(of: group.id) }
        }
        .confirmationDialog(
            isHost ? "Delete \(group.name)?" : "Leave \(group.name)?",
            isPresented: $confirmRemove,
            titleVisibility: .visible
        ) {
            Button(isHost ? "Delete group" : "Leave group", role: .destructive) {
                Task { await store.leave(groupID: group.id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(isHost
                 ? "It's removed for everyone in the group."
                 : "It's removed from your list. You can join again with the code before the next round starts.")
        }
    }
}

// MARK: - Empty state ("No groups yet")
struct EmptyGroupsCard: View {
    let isLoading: Bool
    let onRefresh: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "person.2.slash")
                .font(.system(size: 24, weight: .semibold))
                .frame(width: 60, height: 60)
                .background(Theme.mint, in: Circle())

            Text("No groups yet")
                .font(.system(size: 18, weight: .bold))

            Text("Create a group and share the code, or join one with a code from a friend. Your groups show up here.")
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
