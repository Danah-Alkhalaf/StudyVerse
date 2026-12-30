//
//  InviteFriendsSheet.swift
//  StudyVerse
//
//  Lobby → Invite: pick classmates you already chat with, and they get an
//  in-app notification with the group's name and invite code
//  (users/{uid}/notifications, kind "groupInvite"). Sharing the code still works too.
//

import SwiftUI
import FirebaseFirestore

struct InviteFriendsSheet: View {
    let group: GroupModel
    /// The student sending the invites, and the name shown in them.
    let senderID: String
    let senderName: String

    @Environment(\.dismiss) private var dismiss
    @State private var friends: [ChatUser] = []
    @State private var selected: Set<String> = []
    @State private var isLoading = true
    @State private var isSending = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                VStack(spacing: 0) {
                    content

                    Button(isSending ? "Sending…" : sendTitle) { send() }
                        .buttonStyle(.primaryAction)
                        .disabled(selected.isEmpty || isSending)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 12)
                }
            }
            .foregroundStyle(Theme.indigo)
            .navigationTitle("Invite friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task { await loadFriends() }
            .alert("Invites", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("OK") { if !isSending { dismiss() } }
            } message: {
                Text(message ?? "")
            }
        }
    }

    private var sendTitle: String {
        selected.isEmpty ? "Pick friends to invite" : "Send \(selected.count) invite\(selected.count == 1 ? "" : "s")"
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            ProgressView().tint(Theme.indigo)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if friends.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "person.2.slash")
                    .scaledFont(size: 34, weight: .semibold)
                    .foregroundStyle(Theme.muted)
                Text("No friends to invite yet")
                    .scaledFont(size: 17, weight: .bold)
                Text("Classmates you chat with show up here. You can still share the code \(group.inviteCode).")
                    .scaledFont(size: 14)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("They'll get a notification with the code \(group.inviteCode).")
                        .scaledFont(size: 14)
                        .foregroundStyle(Theme.muted)

                    ForEach(friends) { friend in
                        friendRow(friend)
                    }
                }
                .padding(20)
            }
        }
    }

    private func friendRow(_ friend: ChatUser) -> some View {
        let isOn = selected.contains(friend.id)
        return Button {
            if isOn { selected.remove(friend.id) } else { selected.insert(friend.id) }
        } label: {
            HStack(spacing: 12) {
                SavedAvatarView(userID: friend.id, size: 38) {
                    QuizAvatarView(initials: LobbyView.initials(for: friend.fullName.isEmpty ? friend.handle : friend.fullName),
                                   size: 38, color: Theme.sky)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(friend.fullName.isEmpty ? friend.handle : friend.fullName)
                        .scaledFont(size: 16, weight: .semibold)
                        .lineLimit(1)
                    if !friend.username.isEmpty {
                        Text(friend.handle)
                            .scaledFont(size: 13)
                            .foregroundStyle(Theme.muted)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .scaledFont(size: 22, weight: .semibold)
                    .foregroundStyle(isOn ? Theme.indigo : Theme.muted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(isOn ? Theme.yellow.opacity(0.45) : AppTheme.surface,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(friend.fullName.isEmpty ? friend.handle : friend.fullName)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: - Data

    /// Students the sender shares a chat with (1-to-1 or group chats), minus people already in the group.
    private func loadFriends() async {
        defer { isLoading = false }
        let me = senderID
        do {
            let chats = try await Firestore.firestore().collection("chats")
                .whereField("participants", arrayContains: me)
                .getDocuments()
            var ids = Set<String>()
            for document in chats.documents {
                let participants = document.data()["participants"] as? [String] ?? []
                ids.formUnion(participants)
            }
            ids.subtract(group.memberIDs)
            ids.remove(me)

            var found: [ChatUser] = []
            for id in ids {
                if let user = await ChatService.shared.fetchUser(id: id), !user.isTutor,
                   user.role.lowercased() != "admin" {
                    found.append(user)
                }
            }
            friends = found.sorted {
                ($0.fullName.isEmpty ? $0.handle : $0.fullName)
                    .localizedCaseInsensitiveCompare($1.fullName.isEmpty ? $1.handle : $1.fullName) == .orderedAscending
            }
        } catch {
            message = "Couldn't load your friends. Check your connection, or share the code instead."
        }
    }

    private func send() {
        let ids = Array(selected)
        isSending = true
        Task {
            defer { isSending = false }
            let note = AppNotification(
                kind: .groupInvite,
                title: "Group quiz invite",
                body: "\(senderName) invited you to “\(group.name)”. Open Courses › Group Quiz › Join and enter the code \(group.inviteCode)."
            )
            do {
                try await ChannelService.shared.notify(studentIds: ids, notification: note)
                message = "Sent! \(ids.count == 1 ? "Your friend" : "Your friends") will see it in their notifications."
                selected = []
            } catch {
                message = "Couldn't send the invites. (\(error.localizedDescription))"
            }
        }
    }
}
