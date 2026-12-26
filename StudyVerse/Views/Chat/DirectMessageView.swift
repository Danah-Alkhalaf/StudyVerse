import SwiftUI
import PhotosUI

/// One conversation (1-to-1 or group), styled like the StudyVerse design.
struct DirectMessageView: View {
    @State private var viewModel: ChatViewModel
    @Environment(\.dismiss) private var dismiss

    // Attachment pickers
    @State private var showsPhotoPicker = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var showsDocumentPicker = false
    @State private var showsQuizPicker = false
    @State private var openedQuiz: OpenedQuiz?     // a shared quiz you tapped
    @State private var profileUserId: String?      // group chats: tap a sender's avatar
    @State private var showsQuestions = false      // study session questions
    @State private var confirmEndSession = false

    init(chat: ChatModel) {
        _viewModel = State(initialValue: ChatViewModel(chat: chat, currentUserId: CurrentUser.id))
    }

    var body: some View {
        screen.hidesFloatingTabBar()      // no navbar inside chats (like WhatsApp)
    }

    @ViewBuilder
    private var screen: some View {
        VStack(spacing: 0) {
            if let session = viewModel.session {
                StudySessionBar(session: session,
                                questionCount: viewModel.sessionQuestions.count,
                                openQuestionCount: viewModel.openQuestionCount,
                                canEnd: viewModel.canManageSession,
                                onShowQuestions: { showsQuestions = true },
                                onEnd: { confirmEndSession = true })
            }
            messagesList

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
                    .padding(.top, 4)
            }

            if let blockedId = blockedOtherUserId {
                blockedBar(blockedId)
            } else if viewModel.canPost {
                inputBar
            } else {
                Label("Only tutors can send messages in this group", systemImage: "lock")
                    .font(.footnote)
                    .foregroundStyle(Color.svSecondary)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .overlay(alignment: .top) { Divider() }
            }
        }
        .sheet(isPresented: $showsQuestions) {
            SessionQuestionsSheet(viewModel: viewModel) { id in
                showsQuestions = false
                viewModel.focusedMessageId = id
            }
        }
        .studyPopup(isPresented: $confirmEndSession,
                    icon: "book.closed",
                    title: "End the study session?",
                    message: "The chat will show a summary with the open questions.",
                    actionTitle: "End Session") {
            Task {
                if !(await viewModel.endSession()) {
                    viewModel.errorMessage = "Couldn't end the session. Check your connection and try again."
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Avatar + name on the left; tapping it opens Contact Info or Group Info
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink {
                    infoScreen
                } label: {
                    header
                }
                .buttonStyle(.plain)
                .accessibilityHint(viewModel.chat.isGroup ? "Shows group info" : "Shows contact info")
            }
            .sharedBackgroundVisibility(.hidden)   // no glass bubble behind the name

            // ⓘ on the right opens the same screen
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    infoScreen
                } label: {
                    Image(systemName: "info.circle")
                }
                .accessibilityLabel(viewModel.chat.isGroup ? "Group info" : "Contact info")
            }
        }
        .navigationDestination(item: $profileUserId) { userId in
            UserProfileView(userId: userId)
                .hidesFloatingTabBar()
        }
        .navigationDestination(item: $openedQuiz) { opened in
            SharedQuizView(shared: opened.quiz,
                           earnsXP: !viewModel.isTutor(viewModel.currentUserId))
        }
        .task {
            BlockList.shared.start()
            await viewModel.loadUsers()
        }
        .onAppear { viewModel.startListening() }
        .onDisappear { viewModel.stopListening() }
    }

    /// Contact Info for 1-to-1 chats, Group Info for groups.
    @ViewBuilder
    private var infoScreen: some View {
        if viewModel.chat.isGroup {
            GroupInfoView(viewModel: viewModel) {
                dismiss()   // after leaving/deleting, go back to the chats list
            }
        } else if let otherId = viewModel.otherUserId {
            ContactInfoView(userId: otherId, isInsideChat: true)
        }
    }

    // MARK: - Header (avatar + name + subtitle)

    private var header: some View {
        HStack(spacing: 8) {
            AvatarView(name: viewModel.title, isGroup: viewModel.chat.isGroup, size: AvatarSize.small,
                       photo: viewModel.chat.groupPhoto,
                       avatar: viewModel.otherUserId.flatMap { viewModel.users[$0]?.avatar })
            VStack(alignment: .leading, spacing: 0) {
                Text(viewModel.title)
                    .font(.svRowTitle)
                if !viewModel.subtitle.isEmpty {
                    Text(viewModel.subtitle)
                        .font(.svMeta)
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
                if let created = viewModel.createdGroupText {
                    Text(created)
                        .font(.svMeta)
                        .foregroundStyle(Color.svSecondary)
                        .padding(.top, 16)
                } else if viewModel.messages.isEmpty {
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
                        if message.isEvent {
                            ChatEventRow(message: message) {
                                await viewModel.createAISummary(for: message)
                            }
                            .id(message.id)
                        } else {
                        MessageBubble(
                            message: message,
                            isMine: isMine,
                            showSender: viewModel.chat.isGroup && !isMine,
                            senderHandle: viewModel.handle(for: message.senderId),
                            isTutor: viewModel.isTutor(message.senderId),
                            senderAvatar: viewModel.users[message.senderId]?.avatar,
                            isFromBlockedUser: viewModel.chat.isGroup && BlockList.shared.isBlocked(message.senderId),
                            onAvatarTap: { profileUserId = message.senderId },
                            onOpenQuiz: { quiz in
                                openedQuiz = OpenedQuiz(id: message.id ?? UUID().uuidString, quiz: quiz)
                            },
                            canMarkAnswered: viewModel.canMarkAnswered(message),
                            onToggleAnswered: { Task { await viewModel.toggleAnswered(message) } }
                        )
                        .background {
                            // Search result: lit up for a moment
                            if let focused = viewModel.focusedMessageId, focused == message.id {
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(Color.svPurple.opacity(0.12))
                                    .padding(-6)
                            }
                        }
                        .id(message.id)
                        }
                    }
                }
                .padding()
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: viewModel.messages.count) {
                if viewModel.focusedMessageId == nil, let lastId = viewModel.messages.last?.id {
                    withAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                }
            }
            .task(id: viewModel.focusedMessageId) { await showFocusedMessage(with: proxy) }
        }
    }

    /// Scrolls to the message picked in Group Info → Search, then clears the highlight.
    private func showFocusedMessage(with proxy: ScrollViewProxy) async {
        guard let focused = viewModel.focusedMessageId else { return }
        let target: String? = focused           // same type as the rows' .id(message.id)
        // Once while the screen slides back, and once more when the rows around it have loaded.
        for _ in 0..<2 {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            withAnimation { proxy.scrollTo(target, anchor: .center) }
        }
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        withAnimation { viewModel.focusedMessageId = nil }
    }

    /// Show "Today" / "Yesterday" / a date when the day changes.
    private func showsDayLabel(at index: Int) -> Bool {
        guard index > 0 else { return true }
        let previous = viewModel.messages[index - 1].timestamp ?? .now
        let current = viewModel.messages[index].timestamp ?? .now
        return !Calendar.current.isDate(previous, inSameDayAs: current)
    }

    // MARK: - Blocked

    /// The other person in a 1-to-1 chat, if you blocked them.
    private var blockedOtherUserId: String? {
        guard !viewModel.chat.isGroup, let otherId = viewModel.otherUserId,
              BlockList.shared.isBlocked(otherId) else { return nil }
        return otherId
    }

    private func blockedBar(_ userId: String) -> some View {
        VStack(spacing: 8) {
            Text("You blocked \(viewModel.handle(for: userId)).")
                .font(.footnote)
                .foregroundStyle(Color.svSecondary)
            Button("Unblock") {
                Task { try? await BlockList.shared.unblock(userId) }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.svPurple)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .overlay(alignment: .top) { Divider() }
    }

    // MARK: - Input

    private var inputBar: some View {
        VStack(spacing: 8) {
            if let pending = viewModel.pendingAttachment {
                AttachmentPreviewBar(attachment: pending) { viewModel.removeAttachment() }
            } else if let quiz = viewModel.pendingQuiz {
                QuizPreviewBar(shared: quiz) { viewModel.pendingQuiz = nil }
            } else if viewModel.isPreparingAttachment {
                ProgressView("Preparing your file…")
                    .font(.caption)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            inputRow
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
        .overlay(alignment: .top) { Divider() }
        .photosPicker(isPresented: $showsPhotoPicker, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            Task { await viewModel.attachPhoto(item) }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            CameraPicker(onCapture: { image in
                Task { await viewModel.attachCameraPhoto(image) }
            }, onClose: { showsCamera = false })
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $showsDocumentPicker, allowedContentTypes: [.pdf]) { result in
            Task { await viewModel.attachDocument(result) }
        }
        .sheet(isPresented: $showsQuizPicker) {
            QuizPickerSheet { viewModel.attachQuiz($0) }
        }
    }

    /// + menu, message box and Send button.
    private var inputRow: some View {
        HStack(alignment: .bottom, spacing: 10) {
            Menu {
                Button { showsPhotoPicker = true } label: { Label("Photo", systemImage: "photo") }
                Button { showsCamera = true } label: { Label("Camera", systemImage: "camera") }
                    .disabled(!CameraPicker.isAvailable)        // no camera in the Simulator
                Button { showsDocumentPicker = true } label: { Label("Document (PDF)", systemImage: "doc") }
                if !viewModel.isTutor(viewModel.currentUserId) {        // tutors have no Courses tab
                    Button { showsQuizPicker = true } label: { Label("Quiz", systemImage: "checklist") }
                }
            } label: {
                Image(systemName: "plus")
                    .font(.headline)
                    .frame(width: 40, height: 40)
                    .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 12))
            }
            .foregroundStyle(Color.svPurple)
            .disabled(viewModel.isSending || viewModel.isPreparingAttachment)
            .accessibilityLabel("Add attachment")

            // During a study session: send the next message as a ❓ question
            if viewModel.session != nil && viewModel.pendingAttachment == nil && viewModel.pendingQuiz == nil {
                Button {
                    viewModel.isAskingQuestion.toggle()
                } label: {
                    Image(systemName: "questionmark")
                        .font(.headline)
                        .foregroundStyle(viewModel.isAskingQuestion ? Color.white : Color.svPurple)
                        .frame(width: 40, height: 40)
                        .background(viewModel.isAskingQuestion ? Color.svPurple : Color.svTeal,
                                    in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Send as a question")
                .accessibilityAddTraits(viewModel.isAskingQuestion ? .isSelected : [])
            }

            TextField(viewModel.isAskingQuestion ? "Ask a question…"
                      : viewModel.pendingAttachment == nil && viewModel.pendingQuiz == nil ? "Type a message…" : "Add a caption…",
                      text: $viewModel.newMessageText, axis: .vertical)
                .lineLimit(1...5)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 20))

            Button {
                viewModel.send()
            } label: {
                Group {
                    if viewModel.isSending {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "paperplane.fill")
                            .font(.headline)
                    }
                }
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(viewModel.canSend || viewModel.isSending ? Color.svPurple : Color.svPurple.opacity(0.4),
                            in: RoundedRectangle(cornerRadius: 12))
            }
            .disabled(!viewModel.canSend)
            .accessibilityLabel(viewModel.isSending ? "Sending" : "Send message")
        }
    }
}

// MARK: - Day label

struct DayLabel: View {
    let date: Date

    var body: some View {
        Text(label)
            .font(.svMetaBold)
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
    var senderAvatar: AvatarConfig? = nil
    var isFromBlockedUser = false
    var onAvatarTap: (() -> Void)? = nil
    var onOpenQuiz: (SharedQuiz) -> Void = { _ in }
    var canMarkAnswered = false             // study session questions
    var onToggleAnswered: () -> Void = {}

    private var isQuestion: Bool { message.isQuestion ?? false }

    /// A photo, PDF or quiz sits closer to the bubble's edge than plain text.
    private var showsCard: Bool {
        !isFromBlockedUser && (message.attachment != nil || message.sharedQuiz != nil)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if isMine { Spacer(minLength: 60) }

            if showSender {
                Button { onAvatarTap?() } label: {
                    AvatarView(name: senderHandle, size: AvatarSize.tiny, avatar: senderAvatar)
                }
                .buttonStyle(.plain)
                .disabled(onAvatarTap == nil)
                .accessibilityLabel("View \(senderHandle)'s profile")
            }

            VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                if showSender {
                    HStack(spacing: 6) {
                        Text(senderHandle)
                            .font(.svMetaBold)
                        if isTutor {
                            Text("Tutor")
                                .font(.svBadge)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.svPurple, in: Capsule())
                        }
                    }
                    .foregroundStyle(Color.svPurple)
                }

                VStack(alignment: .leading, spacing: 8) {
                    if isFromBlockedUser {
                        Label("Message from a blocked user", systemImage: "nosign")
                            .font(.footnote.italic())
                            .opacity(0.8)
                    } else if let attachment = message.attachment {
                        MessageAttachmentView(attachment: attachment,
                                              messageId: message.id ?? UUID().uuidString,
                                              isMine: isMine)
                    } else if let quiz = message.sharedQuiz {
                        SharedQuizCard(shared: quiz, isMine: isMine) { onOpenQuiz(quiz) }
                    }
                    if isQuestion && !isFromBlockedUser {
                        Label("Question", systemImage: "questionmark.bubble.fill")
                            .font(.svMetaBold)
                            .opacity(0.85)
                    }
                    if !message.text.isEmpty && !isFromBlockedUser {
                        Text(message.text)
                    }
                }
                .padding(.horizontal, showsCard ? 6 : 14)
                .padding(.vertical, showsCard ? 6 : 10)
                .foregroundStyle(isMine ? Color.white : Color.svPurple)
                .background(isMine ? Color.svPurple : Color.svTeal,
                            in: RoundedRectangle(cornerRadius: 16))

                if isQuestion && !isFromBlockedUser {
                    answeredControl
                }

                if let time = message.timestamp {
                    Text(time.formatted(date: .omitted, time: .shortened))
                        .font(.svMeta)
                        .foregroundStyle(Color.svSecondary)
                }
            }

            if !isMine { Spacer(minLength: 60) }
        }
    }

    /// "✓ Answered", or a "Mark answered" button for the asker, admins and tutors.
    @ViewBuilder
    private var answeredControl: some View {
        let answered = message.answered ?? false
        if canMarkAnswered {
            Button(action: onToggleAnswered) {
                Label(answered ? "Answered" : "Mark answered",
                      systemImage: answered ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(.svMetaBold)
                    .foregroundStyle(answered ? AppTheme.success : Color.svPurple)
            }
            .buttonStyle(.plain)
            .accessibilityHint(answered ? "Marks the question as open again" : "Marks the question as answered")
        } else if answered {
            Label("Answered", systemImage: "checkmark.circle.fill")
                .font(.svMetaBold)
                .foregroundStyle(AppTheme.success)
        }
    }
}
