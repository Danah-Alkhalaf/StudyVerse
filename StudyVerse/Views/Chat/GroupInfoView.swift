import SwiftUI

/// Group Info: name, members (with Tutor / Group Admin badges), leave or delete the group.
/// Opened by tapping the group's header or ⓘ in the conversation. (Task: 27 Nov, GroupChatView)
struct GroupInfoView: View {
    let viewModel: ChatViewModel
    let onLeftGroup: () -> Void      // closes the conversation after leaving / deleting

    @State private var showAllMembers = false
    @State private var confirmLeave = false
    @State private var confirmDelete = false
    @State private var isWorking = false
    @State private var errorMessage: String?

    // Member sheet
    @State private var selectedMember: SelectedMember?
    @State private var pendingAction: MemberAction?
    @State private var removeTarget: String?
    @State private var confirmRemove = false
    @State private var openedChat: ChatModel?
    @State private var showChat = false
    @State private var infoUserId: String?
    @State private var showInfo = false
    @State private var showReport = false
    @State private var showAddMembers = false
    @State private var isUpdatingPhoto = false
    @State private var photoError: String?

    // Study session
    @State private var showStartSession = false
    @State private var confirmEndSession = false

    // Search
    @State private var showSearch = false
    @State private var foundMessageId: String?
    @Environment(\.dismiss) private var dismiss

    private var members: [String] { viewModel.sortedMemberIds }
    private var visibleMembers: [String] { showAllMembers ? members : Array(members.prefix(4)) }

    var body: some View {
        screen.hidesFloatingTabBar()      // no navbar inside chats (like WhatsApp)
    }

    @ViewBuilder
    private var screen: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                actionButtons
                studySessionSection
                if viewModel.canChangeTutorsOnly { tutorsOnlySection }
                membersSection
                bottomActions
            }
            .padding()
        }
        .foregroundStyle(Color.svPurple)
        .navigationTitle("Group Info")
        .navigationBarTitleDisplayMode(.inline)
        .studyPopup(isPresented: $confirmLeave,
                    icon: "rectangle.portrait.and.arrow.right",
                    title: "Leave \(viewModel.title)?",
                    message: leaveMessage,
                    actionTitle: "Leave Group") { Task { await leave() } }
        .studyPopup(isPresented: $confirmDelete,
                    icon: "trash",
                    title: "Delete \(viewModel.title)?",
                    message: "This removes the group and its messages for everyone. This cannot be undone.",
                    actionTitle: "Delete Group") { Task { await delete() } }
        .sheet(item: $selectedMember, onDismiss: runPendingAction) { member in
            MemberSheet(
                handle: viewModel.handle(for: member.id),
                avatar: viewModel.users[member.id]?.avatar,
                fullName: viewModel.users[member.id]?.fullName ?? "",
                role: viewModel.users[member.id]?.role ?? "",
                isAdmin: viewModel.chat.isAdmin(member.id),
                canRemove: viewModel.isCurrentUserAdmin,
                onMessage: { close(with: .message(member.id)) },
                onInfo: { close(with: .info(member.id)) },
                onRemove: { close(with: .remove(member.id)) }
            )
        }
        .navigationDestination(isPresented: $showChat) {
            if let openedChat {
                DirectMessageView(chat: openedChat)
            }
        }
        .navigationDestination(isPresented: $showInfo) {
            if let infoUserId {
                ContactInfoView(userId: infoUserId)
            }
        }
        .studyPopup(isPresented: $confirmRemove,
                    icon: "person.badge.minus",
                    title: "Remove \(viewModel.handle(for: removeTarget ?? ""))?",
                    message: "They won't see this group or its messages anymore.",
                    actionTitle: "Remove") {
            if let id = removeTarget { Task { await remove(id) } }
        }
        .studyPopup(isPresented: errorBinding,
                    icon: "exclamationmark.triangle",
                    title: "Something went wrong",
                    message: errorMessage ?? "",
                    actionTitle: "OK",
                    cancelTitle: nil)
        .overlay {
            if isWorking {
                ProgressView()
                    .padding()
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: - Header

    /// Makes the new photo (or nil to remove it) and saves it to the group.
    private func changePhoto(_ makePhoto: @escaping () async throws -> String?) {
        Task {
            isUpdatingPhoto = true
            defer { isUpdatingPhoto = false }
            do {
                let photo = try await makePhoto()
                try await viewModel.updateGroupPhoto(photo)
                photoError = nil
            } catch let error as GroupPhoto.Failure {
                photoError = error.errorDescription
            } catch {
                photoError = "Couldn't update the group photo. Check your connection and try again."
            }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            if viewModel.isCurrentUserAdmin {
                // Admins can add, change or remove the group photo.
                GroupPhotoPicker(photo: viewModel.chat.groupPhoto,
                                 isLoading: isUpdatingPhoto,
                                 error: photoError,
                                 onPick: { item in changePhoto { try await GroupPhoto.make(from: item) } },
                                 onRemove: { changePhoto { nil } })
            } else {
                AvatarView(name: viewModel.title, isGroup: true, size: AvatarSize.large,
                           photo: viewModel.chat.groupPhoto)
            }
            Text(viewModel.title)
                .font(.svProfileName)
                .multilineTextAlignment(.center)
            Text(viewModel.subtitle)
                .font(.svDetails)
                .foregroundStyle(Color.svSecondary)
        }
    }

    // Add Members (group admins only) / Mute / Search
    private var actionButtons: some View {
        HStack(spacing: 10) {
            if viewModel.isCurrentUserAdmin {
                Button {
                    showAddMembers = true
                } label: {
                    actionTile("Add Members", icon: "person.badge.plus")
                }
                .buttonStyle(.plain)
            } else {
                adminOnlyTile("Add Members", icon: "person.badge.plus")
            }
            Button {
                Task {
                    let wasMuted = viewModel.isMuted
                    if !(await viewModel.toggleMute()) {
                        errorMessage = "Couldn't \(wasMuted ? "unmute" : "mute") this group. Check your connection and try again."
                    }
                }
            } label: {
                actionTile(viewModel.isMuted ? "Unmute" : "Mute",
                           icon: viewModel.isMuted ? "bell.slash" : "bell")
            }
            .buttonStyle(.plain)
            Button {
                foundMessageId = nil
                showSearch = true
            } label: {
                actionTile("Search", icon: "magnifyingglass")
            }
            .buttonStyle(.plain)
            .accessibilityHint("Searches this group's messages")
            .sheet(isPresented: $showSearch, onDismiss: openFoundMessage) {
                MessageSearchView(viewModel: viewModel) { id in
                    foundMessageId = id
                    showSearch = false
                }
            }
        }
    }

    private func actionTile(_ title: String, icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
            Text(title)
                .font(.svMetaBold)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 14))
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }

    private func adminOnlyTile(_ title: String, icon: String) -> some View {
        actionTile(title, icon: icon)
            .opacity(0.5)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Only group admins can do this")
    }

    /// After picking a search result: back to the conversation, at that message.
    private func openFoundMessage() {
        guard let id = foundMessageId else { return }
        foundMessageId = nil
        viewModel.focusedMessageId = id
        dismiss()
    }

    // MARK: - Study session

    private var studySessionSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: sessionBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Label("Study session", systemImage: "book")
                        .font(.svRowTitle)
                    Text(sessionDetails)
                        .font(.svMeta)
                        .foregroundStyle(Color.svSecondary)
                }
            }
            .tint(Color.svPurple)
            .disabled(!viewModel.canManageSession)
        }
        .padding(14)
        .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 16))
        .sheet(isPresented: $showStartSession) {
            StartSessionSheet { topic in
                await viewModel.startSession(topic: topic)
            }
        }
        .studyPopup(isPresented: $confirmEndSession,
                    icon: "book.closed",
                    title: "End the study session?",
                    message: "The chat will show a summary with the open questions.",
                    actionTitle: "End Session") {
            Task {
                if !(await viewModel.endSession()) {
                    errorMessage = "Couldn't end the session. Check your connection and try again."
                }
            }
        }
    }

    private var sessionDetails: String {
        if let session = viewModel.session {
            let topic = session.topic.isEmpty ? "" : "\(session.topic) · "
            return "Live: \(topic)started \(session.startedAt.formatted(date: .omitted, time: .shortened))"
        }
        if viewModel.opensWhenSessionStarts {
            return "Turn on to start revising together. Everyone gets notified, and students can post again."
        }
        return viewModel.canManageSession
            ? "Turn on to start revising together. Everyone gets notified."
            : "Group admins and tutors can start a session."
    }

    /// On → asks for the topic; off → asks before ending.
    private var sessionBinding: Binding<Bool> {
        Binding(
            get: { viewModel.session != nil },
            set: { isOn in
                if isOn { showStartSession = true } else { confirmEndSession = true }
            }
        )
    }

    // MARK: - Only tutors can post (tutors only)

    private var tutorsOnlySection: some View {
        Toggle(isOn: tutorsOnlyBinding) {
            VStack(alignment: .leading, spacing: 2) {
                Label("Only tutors can post", systemImage: "lock")
                    .font(.svRowTitle)
                Text(viewModel.session == nil ? "Students can read but not reply."
                                              : "Off during a study session, so students can ask questions.")
                    .font(.svMeta)
                    .foregroundStyle(Color.svSecondary)
            }
        }
        .tint(Color.svPurple)
        .disabled(viewModel.session != nil)
        .padding(14)
        .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 16))
    }

    private var tutorsOnlyBinding: Binding<Bool> {
        Binding(
            get: { viewModel.chat.isTutorsOnly },
            set: { isOn in
                Task {
                    if !(await viewModel.setTutorsOnly(isOn)) {
                        errorMessage = "Couldn't change who can post. Check your connection and try again."
                    }
                }
            }
        )
    }

    // MARK: - Members

    private var membersSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Members")
                .font(.svSectionTitle)
                .padding(.bottom, 4)

            ForEach(visibleMembers, id: \.self) { id in
                let row = GroupMemberRow(
                    title: id == viewModel.currentUserId ? "You" : viewModel.handle(for: id),
                    avatarName: viewModel.handle(for: id),
                    isTutor: viewModel.isTutor(id),
                    isAdmin: viewModel.chat.isAdmin(id),
                    avatar: viewModel.users[id]?.avatar
                )
                if id == viewModel.currentUserId {
                    row
                } else {
                    Button {
                        selectedMember = SelectedMember(id: id)
                    } label: {
                        row.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows options for this member")
                }
                if id != visibleMembers.last {   // no line under the last member
                    Divider()
                        .padding(.leading, AvatarSize.medium + 12)
                }
            }

            if members.count > 4 {
                Button(showAllMembers ? "Show less" : "View all \(members.count) members") {
                    showAllMembers.toggle()
                }
                .font(.svAction)
                .padding(.top, 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $showAddMembers) {
            AddGroupMembersView(existingMemberIds: viewModel.chat.participants) { ids in
                await viewModel.addMembers(ids)
            }
        }
    }

    // MARK: - Report / Leave / Delete

    private var bottomActions: some View {
        VStack(spacing: 0) {
            Divider()
            Button {
                showReport = true
            } label: {
                rowLabel("Report Group", icon: "flag")
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showReport) {
                ReportSheet(
                    kind: .group,
                    targetId: viewModel.chat.id ?? "",
                    targetName: viewModel.title,
                    chatId: viewModel.chat.id
                )
            }
            Divider()
            Button {
                confirmLeave = true
            } label: {
                rowLabel("Leave Group", icon: "rectangle.portrait.and.arrow.right")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.red)

            if viewModel.isCurrentUserAdmin {
                Divider()
                Button {
                    confirmDelete = true
                } label: {
                    rowLabel("Delete Group", icon: "trash")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
            }
        }
    }

    private func rowLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 24)
            Text(title)
                .font(.svAction)
            Spacer()
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private var leaveMessage: String {
        var message = "You won't get messages from this group anymore."
        if let next = viewModel.nextAdminId {
            message += " \(viewModel.handle(for: next)) will become the group admin."
        }
        if viewModel.isLastTutorInTutorsOnlyGroup {
            message += " Students will be able to post."
        }
        return message
    }

    private func leave() async {
        isWorking = true
        defer { isWorking = false }
        if await viewModel.leaveGroup() {
            onLeftGroup()
        } else {
            errorMessage = "Couldn't leave the group. Check your connection and try again."
        }
    }

    private func delete() async {
        isWorking = true
        defer { isWorking = false }
        if await viewModel.deleteGroup() {
            onLeftGroup()
        } else {
            errorMessage = "Couldn't delete the group. Check your connection and try again."
        }
    }

    // MARK: - Member sheet actions

    /// Close the sheet first, then do the action once it's gone (in runPendingAction).
    private func close(with action: MemberAction) {
        pendingAction = action
        selectedMember = nil
    }

    private func runPendingAction() {
        guard let action = pendingAction else { return }
        pendingAction = nil
        switch action {
        case .message(let id):
            Task {
                isWorking = true
                defer { isWorking = false }
                if let chat = await viewModel.openDirectChat(with: id) {
                    openedChat = chat
                    showChat = true
                } else {
                    errorMessage = "Couldn't open the chat. Check your connection and try again."
                }
            }
        case .info(let id):
            infoUserId = id
            showInfo = true
        case .remove(let id):
            removeTarget = id
            confirmRemove = true
        }
    }

    private func remove(_ id: String) async {
        isWorking = true
        defer { isWorking = false }
        if !(await viewModel.removeMember(id)) {
            errorMessage = "Couldn't remove this member. Check your connection and try again."
        }
        removeTarget = nil
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }
}

// MARK: - Member sheet

struct SelectedMember: Identifiable {
    let id: String
}

enum MemberAction {
    case message(String)
    case info(String)
    case remove(String)
}

/// Bottom sheet shown when you tap a member in Group Info.
/// Sized to its content (no empty space) and styled like the app's other sheets.
struct MemberSheet: View {
    let handle: String
    var avatar: AvatarConfig? = nil
    let fullName: String
    let role: String
    let isAdmin: Bool
    let canRemove: Bool          // only group admins can remove people
    let onMessage: () -> Void
    let onInfo: () -> Void
    let onRemove: () -> Void

    @State private var contentHeight: CGFloat = 420

    /// "Test Student · Student · Group Admin"
    private var details: String {
        var parts: [String] = []
        if !fullName.isEmpty { parts.append(fullName) }
        if !role.isEmpty { parts.append(role.capitalized) }
        if isAdmin { parts.append("Group Admin") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(spacing: 0) {
            // Drag handle
            Capsule()
                .fill(Color.svTeal)
                .frame(width: 44, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 20)

            AvatarView(name: handle, size: AvatarSize.large, avatar: avatar)
                .padding(.bottom, 16)

            Text(handle)
                .font(.svProfileName)
                .multilineTextAlignment(.center)

            if !details.isEmpty {
                Text(details)
                    .font(.svDetails)
                    .foregroundStyle(Color.svSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
            }

            VStack(spacing: 12) {
                Button(action: onMessage) {
                    Label("Message", systemImage: "bubble.left.fill")
                        .font(.svButton)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.svPurple, in: Capsule())
                }
                .buttonStyle(.plain)

                Button(action: onInfo) {
                    Label("Info", systemImage: "info.circle")
                        .font(.svButton)
                        .foregroundStyle(Color.svPurple)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .overlay(Capsule().stroke(Color.svPurple, lineWidth: 2))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)

                if canRemove {
                    Button(action: onRemove) {
                        Label("Remove from group", systemImage: "person.badge.minus")
                            .font(.svAction)
                            .foregroundStyle(.red)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 28)
        }
        .foregroundStyle(Color.svPurple)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity)
        // Measure the content so the sheet is exactly as tall as it needs to be
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { newHeight in
            contentHeight = newHeight
        }
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.hidden)          // we draw our own handle above
        .presentationCornerRadius(36)
        .presentationBackground(Color.svSheet)       // solid background so colours match
    }
}
