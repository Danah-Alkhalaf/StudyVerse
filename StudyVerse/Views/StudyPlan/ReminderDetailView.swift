//
//  ReminderDetailView.swift
//  StudyVerse
//
//  Branch: feature/notifications
//  Owner: Fatima Hajeeh
//
//  Opened from a quiz reminder: who sent it, quiz details, the teacher's
//  message, a "remind me 1 hour before" switch, Start Quiz and Add to Study Plan.
//

import SwiftUI
import Combine

struct ReminderDetailView: View {
    let notification: AppNotification
    let quiz: QuizReminder

    @Environment(\.dismiss) private var dismiss
    @StateObject private var planVM = StudyPlanViewModel()
    @State private var remindHourBefore = NotificationSettings.load().hourBefore
    @State private var suppressNext = false
    @State private var showAddToPlan = false
    @State private var showOverview = false
    @State private var feedback: FeedbackMessage?

    private var reminderTimeText: String {
        let fire = quiz.dueDate.addingTimeInterval(-3_600)
        return "\(fire.formatted(.dateTime.weekday(.wide))) at \(fire.formatted(date: .omitted, time: .shortened))"
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Reminder", showsBack: true, onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    tutorRow
                    quizCard
                    if !quiz.message.isEmpty { messageBlock }
                    reminderToggle
                    buttons
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .studyverseBackground()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $showOverview) { QuizOverviewView(quiz: quiz) }
        .sheet(isPresented: $showAddToPlan) {
            AddQuizToPlanSheet(quiz: quiz, planVM: planVM, remind: remindHourBefore)
        }
        .feedbackBanner($feedback)
        .feedbackBanner($planVM.feedback)
        .task { await planVM.load() }
        .onChange(of: remindHourBefore) { _, isOn in Task { await reminderChanged(isOn) } }
    }

    // MARK: Pieces

    private var tutorRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "person").font(.title2).foregroundStyle(AppTheme.primary)
                .frame(width: 56, height: 56).background(AppTheme.card, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(quiz.tutorName).font(.headline).foregroundStyle(AppTheme.textPrimary)
                Text("Tutor · sent \(notification.timeAgo)").font(.footnote).foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            Text("Tutor").font(.caption.weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(AppTheme.primary, in: Capsule())
        }
        .accessibilityElement(children: .combine)
    }

    private var quizCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("QUIZ REMINDER").font(.caption.weight(.semibold)).foregroundStyle(AppTheme.textSecondary)
            Text(quiz.title).font(.title2.bold()).foregroundStyle(AppTheme.textPrimary)
            Divider().overlay(AppTheme.surface.opacity(0.7))
            InfoRow(systemImage: "calendar", title: "Date",
                    value: quiz.dueDate.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
            InfoRow(systemImage: "clock", title: "Time", value: quiz.dueDate.formatted(date: .omitted, time: .shortened))
            InfoRow(systemImage: "doc.text", title: "Quiz", value: "\(quiz.questionCount) questions · \(quiz.minutes) min")
            Text(quiz.dueText)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(quiz.isPastDue ? AppTheme.error : AppTheme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(AppTheme.cardInner, in: Capsule())
        }
        .cardStyle()
    }

    private var messageBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Message from your teacher").font(.footnote.weight(.semibold)).foregroundStyle(AppTheme.textSecondary)
            HStack(alignment: .top, spacing: 8) {
                Rectangle().fill(AppTheme.accent).frame(width: 3)
                Text(quiz.message).font(.body).foregroundStyle(AppTheme.textPrimary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var reminderToggle: some View {
        Toggle(isOn: $remindHourBefore) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Remind me 1 hour before").font(.headline).foregroundStyle(AppTheme.textPrimary)
                Text(reminderTimeText).font(.caption).foregroundStyle(AppTheme.textSecondary)
            }
        }
        .tint(AppTheme.primary)
        .disabled(quiz.isPastDue)
        .padding(.vertical, 4)
    }

    private var buttons: some View {
        VStack(spacing: 12) {
            Button("Start Quiz") { showOverview = true }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(quiz.isPastDue)
            Button("Add to Study Plan") { showAddToPlan = true }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(quiz.isPastDue)
            if quiz.isPastDue {
                Label("This quiz is past its deadline.", systemImage: "exclamationmark.circle")
                    .font(.footnote).foregroundStyle(AppTheme.error)
            }
        }
    }

    // MARK: Actions

    private func reminderChanged(_ isOn: Bool) async {
        if suppressNext { suppressNext = false; return }
        let service = NotificationService.shared

        guard isOn else {
            await service.setHourBeforeReminder(for: quiz, enabled: false)
            feedback = .success("Reminder removed")
            return
        }
        guard await service.requestAuthorizationIfNeeded() else {
            suppressNext = true
            remindHourBefore = false
            feedback = .error("Notifications are off", "Turn them on in Settings to get reminders.")
            return
        }
        await service.setHourBeforeReminder(for: quiz, enabled: true)
        feedback = .success("Reminder set", "We'll remind you \(reminderTimeText.lowercased()).")
    }
}

#Preview {
    NavigationStack { ReminderDetailView(notification: AppNotification.samples[0], quiz: .sample) }
}
