//
//  NotificationSettingsView.swift
//  StudyVerse
//
//  Branch: feature/notifications
//  Owner: Fatima Hajeeh
//
//  Toggles for teacher reminders, Studyverse reminders and quiet hours.
//  Every change is saved and the lock-screen reminders are rescheduled.
//

import SwiftUI

struct NotificationSettingsView: View {
    @StateObject private var viewModel: NotificationSettingsViewModel
    @ObservedObject private var service = NotificationService.shared
    @Environment(\.dismiss) private var dismiss

    init(viewModel: NotificationSettingsViewModel? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel ?? NotificationSettingsViewModel())
    }

    private var timeBinding: Binding<Date> {
        Binding(get: { NotificationSettings.date(fromMinutes: viewModel.settings.dailyReminderMinutes) },
                set: { viewModel.settings.dailyReminderMinutes = NotificationSettings.minutes(from: $0) })
    }
    private var quietStart: Binding<Date> {
        Binding(get: { NotificationSettings.date(fromMinutes: viewModel.settings.quietStartMinutes) },
                set: { viewModel.settings.quietStartMinutes = NotificationSettings.minutes(from: $0) })
    }
    private var quietEnd: Binding<Date> {
        Binding(get: { NotificationSettings.date(fromMinutes: viewModel.settings.quietEndMinutes) },
                set: { viewModel.settings.quietEndMinutes = NotificationSettings.minutes(from: $0) })
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Notification Settings", showsBack: true, onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if service.isDenied { NotificationPermissionCard() }

                    section("From your teacher") {
                        toggleRow("Quiz reminders", "Get reminded about quizzes set by your teacher",
                                  $viewModel.settings.quizReminders)
                        Divider()
                        toggleRow("1 day before the quiz", "Reminder the day before", $viewModel.settings.dayBefore)
                            .disabled(!viewModel.settings.quizReminders)
                            .opacity(viewModel.settings.quizReminders ? 1 : 0.5)
                        Divider()
                        toggleRow("1 hour before the quiz", "Reminder one hour before", $viewModel.settings.hourBefore)
                            .disabled(!viewModel.settings.quizReminders)
                            .opacity(viewModel.settings.quizReminders ? 1 : 0.5)
                    }

                    section("From Studyverse") {
                        toggleRow("Task reminders", "If you haven't completed a task", $viewModel.settings.taskReminders)
                        Divider()
                        toggleRow("Streak alerts", "Warn me before I lose my streak", $viewModel.settings.streakAlerts)
                        Divider()
                        toggleRow("Weekly goal summary", "Study hours and XP each week", $viewModel.settings.weeklySummary)
                        Divider()
                        timeRow("Daily reminder time", "When task reminders are sent", timeBinding)
                            .disabled(!viewModel.settings.taskReminders)
                            .opacity(viewModel.settings.taskReminders ? 1 : 0.5)
                    }

                    section("Quiet hours") {
                        toggleRow("Pause notifications", viewModel.settings.quietSummary, $viewModel.settings.quietHoursOn)
                        if viewModel.settings.quietHoursOn {
                            Divider()
                            timeRow("From", nil, quietStart)
                            Divider()
                            timeRow("Until", nil, quietEnd)
                        }
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 88)                    // so the last item scrolls clear of the pet button
            }
            .scrollIndicators(.hidden)
        }
        .studyverseBackground()
        .toolbar(.hidden, for: .navigationBar)
        .feedbackBanner($viewModel.feedback)
        .task { await viewModel.onAppear() }
        .onChange(of: viewModel.settings) { _, _ in
            Task { await viewModel.settingsChanged() }
        }
    }

    // MARK: Building blocks

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textSecondary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content() }
                .overlay(alignment: .center) { EmptyView() }
        }
    }

    private func toggleRow(_ title: String, _ subtitle: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(AppTheme.textPrimary)
                Text(subtitle).font(.caption).foregroundStyle(AppTheme.textSecondary)
            }
        }
        .tint(AppTheme.primary)
        .padding(.vertical, 10)
    }

    private func timeRow(_ title: String, _ subtitle: String?, _ selection: Binding<Date>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(AppTheme.textPrimary)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(AppTheme.textSecondary) }
            }
            Spacer()
            DatePicker(title, selection: selection, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .tint(AppTheme.primary)
        }
        .padding(.vertical, 10)
        .frame(minHeight: AppTheme.minTapSize)
    }
}

#Preview {
    NavigationStack { NotificationSettingsView() }
}
