import SwiftUI

/// One conversation (1-to-1 or group), styled like the StudyVerse design.
struct DirectMessageView: View {
    @State private var viewModel: ChatViewModel

    init(chat: ChatModel) {
        _viewModel = State(initialValue: ChatViewModel(chat: chat, currentUserId: CurrentUser.id))
    }

    var body: some View {
        VStack(spacing: 0) {
            messagesList

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
                    .padding(.top, 4)
            }

            inputBar
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Avatar + name on the left. In 1-to-1 chats, tapping it opens Contact Info.
            ToolbarItem(placement: .topBarLeading) {
                if !viewModel.chat.isGroup, let otherId = viewModel.otherUserId {
                    NavigationLink {
                        ContactInfoView(userId: otherId)
                    } label: {
                        header
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows contact info")
                } else {
                    header   // TODO: groups → Group Info
                }
            }
            .sharedBackgroundVisibility(.hidden)   // no glass bubble behind the name

            // ⓘ button on the right — also opens Contact Info (1-to-1 chats)
            if !viewModel.chat.isGroup, let otherId = viewModel.otherUserId {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        ContactInfoView(userId: otherId)
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    .accessibilityLabel("Contact info")
                }
            }
        }
        .task { await viewModel.loadUsers() }
        .onAppear { viewModel.startListening() }
        .onDisappear { viewModel.stopListening() }
    }

    // MARK: - Header (avatar + name + subtitle)

    private var header: some View {
        HStack(spacing: 8) {
            AvatarView(name: viewModel.title, isGroup: viewModel.chat.isGroup, size: 32)
            VStack(alignment: .leading, spacing: 0) {
                Text(viewModel.title)
                    .font(.subheadline.bold())
                if !viewModel.subtitle.isEmpty {
                    Text(viewModel.subtitle)
                        .font(.caption)
                        .foregroundStyle(Color.svSecondary)
                }
            }
        }
        .foregroundStyle(Color.svPurple)
        .fixedSize()   // let the name take its full width in the toolbar
        .accessibilityElement(children: .combine)
    }

    // MARK: - Messages

    private var messagesList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if viewModel.messages.isEmpty {
                    Text("No messages yet. Say hi 👋")
                        .foregroundStyle(Color.svSecondary)
                        .padding(.top, 40)
                }
                LazyVStack(spacing: 10) {
                    ForEach(Array(viewModel.messages.enumerated()), id: \.element.id) { index, message in
                        if showsDayLabel(at: index) {
                            DayLabel(date: message.timestamp ?? .now)
                        }
                        let isMine = viewModel.isMine(message)
                        MessageBubble(
                            message: message,
                            isMine: isMine,
                            showSender: viewModel.chat.isGroup && !isMine,
                            senderHandle: viewModel.handle(for: message.senderId),
                            isTutor: viewModel.isTutor(message.senderId)
                        )
                        .id(message.id)
                    }
                }
                .padding()
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: viewModel.messages.count) {
                if let lastId = viewModel.messages.last?.id {
                    withAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                }
            }
        }
    }

    /// Show "Today" / "Yesterday" / a date when the day changes.
    private func showsDayLabel(at index: Int) -> Bool {
        guard index > 0 else { return true }
        let previous = viewModel.messages[index - 1].timestamp ?? .now
        let current = viewModel.messages[index].timestamp ?? .now
        return !Calendar.current.isDate(previous, inSameDayAs: current)
    }

    // MARK: - Input

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            Button {
                // TODO (30 Nov task): attachments sheet — Photo, Camera, Document, Quiz
            } label: {
                Image(systemName: "plus")
                    .font(.headline)
                    .frame(width: 40, height: 40)
                    .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 12))
            }
            .foregroundStyle(Color.svPurple)
            .disabled(true)
            .accessibilityLabel("Add attachment")

            TextField("Type a message…", text: $viewModel.newMessageText, axis: .vertical)
                .lineLimit(1...5)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 20))

            Button {
                viewModel.send()
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(viewModel.canSend ? Color.svPurple : Color.svPurple.opacity(0.4),
                                in: RoundedRectangle(cornerRadius: 12))
            }
            .disabled(!viewModel.canSend)
            .accessibilityLabel("Send message")
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
        .overlay(alignment: .top) { Divider() }
    }
}

// MARK: - Day label

struct DayLabel: View {
    let date: Date

    var body: some View {
        Text(label)
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.svSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.svTealLight, in: Capsule())
            .padding(.vertical, 6)
    }

    private var label: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}

// MARK: - Bubble

struct MessageBubble: View {
    let message: MessageModel
    let isMine: Bool
    let showSender: Bool        // groups: show who sent it
    let senderHandle: String
    let isTutor: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if isMine { Spacer(minLength: 60) }

            if showSender {
                AvatarView(name: senderHandle, size: 28)
            }

            VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                if showSender {
                    HStack(spacing: 6) {
                        Text(senderHandle)
                            .font(.caption.weight(.semibold))
                        if isTutor {
                            Text("Tutor")
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.svPurple, in: Capsule())
                        }
                    }
                    .foregroundStyle(Color.svPurple)
                }

                Text(message.text)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .foregroundStyle(isMine ? Color.white : Color.svPurple)
                    .background(isMine ? Color.svPurple : Color.svTeal,
                                in: RoundedRectangle(cornerRadius: 16))

                if let time = message.timestamp {
                    Text(time.formatted(date: .omitted, time: .shortened))
                        .font(.caption2)
                        .foregroundStyle(Color.svSecondary)
                }
            }

            if !isMine { Spacer(minLength: 60) }
        }
    }
}
