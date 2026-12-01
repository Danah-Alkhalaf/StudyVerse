//
//  NotificationsView.swift
//  StudyVerse
//
//  Branch: feature/notifications
//  Owner: Fatima Hajeeh
//
//  List of notifications (unread dot, swipe to delete, mark all as read),
//  the "No notifications yet" empty state, loading + error states, and a card
//  that explains how to turn notifications back on if iOS permission is denied.
//

import SwiftUI

struct NotificationsView: View {
    @StateObject private var viewModel: NotificationListViewModel
    @ObservedObject private var service = NotificationService.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showSettings = false
    @State private var selected: AppNotification?

    init(viewModel: NotificationListViewModel = NotificationListViewModel()) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    private var detailBinding: Binding<Bool> {
        Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Notifications", showsBack: true, onBack: { dismiss() }) {
                HeaderCircleButton(systemImage: "slider.horizontal.3", label: "Notification settings") { showSettings = true }
            }

            if service.isDenied {
                NotificationPermissionCard()
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.bottom, 8)
            }
            content
        }
        .studyverseBackground()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $showSettings) { NotificationSettingsView() }
        .navigationDestination(isPresented: detailBinding) {
            if let selected, let quiz = selected.quiz { ReminderDetailView(notification: selected, quiz: quiz) }
        }
        .feedbackBanner($viewModel.feedback)
        .task {
            viewModel.startListening()
            await service.refreshStatus()
        }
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
                               message: "Reminders from your teacher and Studyverse will appear here.")
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.top, 8)
                Spacer()
            } else {
                list
            }
        }
    }

    private var list: some View {
        List {
            if viewModel.unreadCount > 0 {
                HStack {
                    Spacer()
                    Button("Mark all as read") { Task { await viewModel.markAllRead() } }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primary)
                        .frame(minHeight: AppTheme.minTapSize)
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: AppTheme.screenPadding, bottom: 0, trailing: AppTheme.screenPadding))
            }

            ForEach(viewModel.items) { item in
                NotificationRow(item: item)
                    .listRowInsets(EdgeInsets(top: 6, leading: AppTheme.screenPadding, bottom: 6, trailing: AppTheme.screenPadding))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .contentShape(Rectangle())
                    .onTapGesture { open(item) }
                    .accessibilityAddTraits(.isButton)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { Task { await viewModel.delete(item) } } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { viewModel.retry() }
    }

    private func open(_ item: AppNotification) {
        Task { await viewModel.markRead(item) }
        if item.quiz != nil { selected = item }
    }
}

// MARK: - Row

struct NotificationRow: View {
    let item: AppNotification

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(systemImage: item.kind.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
                Text(item.body).font(.footnote).foregroundStyle(AppTheme.textSecondary)
                Text(item.timeAgo).font(.caption).foregroundStyle(AppTheme.textSecondary).padding(.top, 2)
            }
            Spacer(minLength: 0)
            if !item.isRead {
                Circle().fill(AppTheme.accent).frame(width: 10, height: 10).padding(.top, 6)
            }
        }
        .cardStyle(padding: 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.isRead ? "" : "Unread. ")\(item.title). \(item.body). \(item.timeAgo)")
    }
}

// MARK: - Permission denied card (also used in settings)

struct NotificationPermissionCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(systemImage: "bell.slash", tint: AppTheme.error)
            VStack(alignment: .leading, spacing: 6) {
                Text("Notifications are turned off").font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("Turn them on in Settings to get quiz and streak reminders on your lock screen.")
                    .font(.footnote).foregroundStyle(AppTheme.textSecondary)
                Button("Open Settings") { NotificationService.shared.openSystemSettings() }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.primary)
                    .frame(minHeight: AppTheme.minTapSize, alignment: .leading)
            }
            Spacer(minLength: 0)
        }
        .cardStyle(padding: 14)
        .accessibilityElement(children: .contain)
    }
}

#Preview("With items") {
    NavigationStack { NotificationsView(viewModel: NotificationListViewModel(previewItems: AppNotification.samples)) }
}

#Preview("Empty") {
    NavigationStack { NotificationsView(viewModel: NotificationListViewModel(previewItems: [])) }
}
