//
//  TutorNotificationsView.swift
//  StudyVerse
//
//  Branch: feature/tutor-notifications
//  Owner: Fatima Hajeeh
//
//  Matches Figma "Tutor Notifications": "Today" / "Earlier" groups, unread dot,
//  time, message preview, a small "Chat" label, and "Mark all as read".
//  Reads users/{uid}/notifications. The chat feature (Malak) writes a document
//  with kind "chat", title = sender name, body = message preview, createdAt, isRead.
//  Includes loading, empty and error states, and success / error banners.
//

import SwiftUI

struct TutorNotificationsView: View {
    @StateObject private var viewModel: NotificationListViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var feedback: FeedbackMessage?
    @State private var pendingDelete: AppNotification?
    var onOpenChat: (() -> Void)?

    init(viewModel: NotificationListViewModel? = nil, onOpenChat: (() -> Void)? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel ?? NotificationListViewModel())
        self.onOpenChat = onOpenChat
    }

    private var today: [AppNotification] { viewModel.items.filter { Calendar.current.isDateInToday($0.createdAt) } }
    private var earlier: [AppNotification] { viewModel.items.filter { !Calendar.current.isDateInToday($0.createdAt) } }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Notifications", showsBack: true, onBack: { dismiss() })
            content
        }
        .studyverseBackground()
        .toolbar(.hidden, for: .navigationBar)
        .feedbackBanner($viewModel.feedback)
        .feedbackBanner($feedback)
        .confirmationDialog("Delete this notification?",
                            isPresented: Binding(get: { pendingDelete != nil },
                                                 set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let item = pendingDelete { Task { await viewModel.delete(item) } }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        }
        .task { viewModel.startListening() }
        .onDisappear { viewModel.stopListening() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            Spacer(); ProgressView("Loading notifications…").tint(AppTheme.primary); Spacer()

        case .failed(let message):
            Spacer()
            EmptyStateCard(systemImage: "wifi.exclamationmark", title: "Something went wrong", message: message) {
                Button("Try Again") { viewModel.retry() }.buttonStyle(PrimaryButtonStyle())
            }
            .padding(.horizontal, AppTheme.screenPadding)
            Spacer()

        case .loaded:
            if viewModel.items.isEmpty {
                EmptyStateCard(systemImage: "bell", title: "No notifications yet",
                               message: "Messages from your students will appear here.")
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.top, 8)
                Spacer()
            } else {
                list
            }
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(today.isEmpty ? "Earlier" : "Today")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Mark all as read") { Task { await viewModel.markAllRead() } }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppTheme.primary)
                        .frame(minHeight: AppTheme.minTapSize)
                        .disabled(viewModel.unreadCount == 0)
                        .opacity(viewModel.unreadCount == 0 ? 0.5 : 1)
                }

                ForEach(today) { card($0) }

                if !today.isEmpty && !earlier.isEmpty {
                    Text("Earlier")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.top, 4)
                        .accessibilityAddTraits(.isHeader)
                }
                ForEach(earlier) { card($0) }
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 24)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private func card(_ item: AppNotification) -> some View {
        Button {
            Task { await viewModel.markRead(item) }
            if let onOpenChat {
                dismiss()              // close this screen first, so it is not left open on the Home tab
                onOpenChat()
            } else {
                feedback = FeedbackMessage(kind: .info, title: "Chat isn't connected yet",
                                           subtitle: "The conversation will open here once the chat screen is added.")
            }
        } label: {
            TutorNotificationCard(item: item)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) { pendingDelete = item } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}

// MARK: - One notification card

private struct TutorNotificationCard: View {
    let item: AppNotification

    private var timeText: String {
        Calendar.current.isDateInToday(item.createdAt)
            ? item.createdAt.formatted(date: .omitted, time: .shortened)
            : item.createdAt.formatted(.dateTime.day().month(.abbreviated))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(String(item.title.prefix(1)).uppercased())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(width: 40, height: 40)
                .background(AppTheme.avatarFill, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    if !item.isRead {
                        Circle().fill(AppTheme.primary).frame(width: 8, height: 8).accessibilityHidden(true)
                    }
                    Spacer(minLength: 8)
                    Text(timeText).font(.caption).foregroundStyle(AppTheme.textSecondary)
                }
                Text(item.body).font(.footnote).foregroundStyle(AppTheme.textSecondary).lineLimit(2)
                Chip(text: item.kind.chipText).padding(.top, 2)
            }
        }
        .foregroundStyle(AppTheme.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(padding: 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.title), \(item.isRead ? "" : "unread, ")\(item.body), \(timeText)")
        .accessibilityHint("Opens the chat")
    }
}

#Preview {
    NavigationStack {
        TutorNotificationsView(viewModel: NotificationListViewModel(previewItems: [
            .init(id: "1", kind: .chat, title: "Sara Ali", body: "Can you explain question 4?",
                  createdAt: .now.addingTimeInterval(-600), isRead: false),
            .init(id: "2", kind: .chat, title: "IT8108 Class Group", body: "Sara: When is the quiz?",
                  createdAt: .now.addingTimeInterval(-300), isRead: false),
            .init(id: "3", kind: .chat, title: "Omar Hassan", body: "Thank you!",
                  createdAt: .now.addingTimeInterval(-90_000), isRead: true)
        ]))
    }
}
