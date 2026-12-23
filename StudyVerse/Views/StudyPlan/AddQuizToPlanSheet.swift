//
//  AddQuizToPlanSheet.swift
//  StudyVerse
//
//  Branch: feature/notifications
//  Owner: Fatima Hajeeh
//
//  "Add to Study Plan" sheet from the reminder screen: choose the day to take
//  the quiz, optionally add a revision session the day before, optionally set
//  the 1 hour reminder.
//

import SwiftUI

struct AddQuizToPlanSheet: View {
    let quiz: QuizReminder
    @ObservedObject var planVM: StudyPlanViewModel
    let remind: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var weekdayIndex: Int
    @State private var addRevision = true
    @State private var remindMe: Bool

    private let letters = ["M", "T", "W", "T", "F", "S", "S"]
    private let dayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    init(quiz: QuizReminder, planVM: StudyPlanViewModel, remind: Bool) {
        self.quiz = quiz
        _planVM = ObservedObject(wrappedValue: planVM)
        self.remind = remind
        _remindMe = State(initialValue: remind)
        let target = max(quiz.dueDate, .now)
        _weekdayIndex = State(initialValue: (Calendar.current.component(.weekday, from: target) + 5) % 7)
    }

    private var reminderTimeText: String {
        let fire = quiz.dueDate.addingTimeInterval(-3_600)
        return "\(fire.formatted(.dateTime.weekday(.wide))) at \(fire.formatted(date: .omitted, time: .shortened))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Add to Study Plan").font(.title3.bold()).foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.subheadline.bold()).foregroundStyle(AppTheme.primary)
                        .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                }
                .accessibilityLabel("Close")
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(quiz.title).font(.headline)
                Text("\(quiz.tutorName) · \(quiz.dueDate.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))) · "
                     + "\(quiz.dueDate.formatted(date: .omitted, time: .shortened)) · \(quiz.minutes) min")
                    .font(.footnote)
            }
            .foregroundStyle(AppTheme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(padding: 14)
            .accessibilityElement(children: .combine)

            VStack(alignment: .leading, spacing: 8) {
                Text("Do the quiz on").font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { index in
                        OptionCircle(title: letters[index], accessibilityName: dayNames[index],
                                     isSelected: weekdayIndex == index) { weekdayIndex = index }
                        if index < 6 { Spacer(minLength: 0) }
                    }
                }
            }

            Toggle(isOn: $addRevision) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add a revision session the day before").font(.subheadline.weight(.semibold))
                    Text("20 min of flashcards").font(.caption).foregroundStyle(AppTheme.textSecondary)
                }
                .foregroundStyle(AppTheme.textPrimary)
            }
            .tint(AppTheme.primary)

            Toggle(isOn: $remindMe) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Remind me 1 hour before").font(.subheadline.weight(.semibold))
                    Text(reminderTimeText).font(.caption).foregroundStyle(AppTheme.textSecondary)
                }
                .foregroundStyle(AppTheme.textPrimary)
            }
            .tint(AppTheme.primary)

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                Button("Cancel") { dismiss() }.buttonStyle(SecondaryButtonStyle())
                Button {
                    Task { await add() }
                } label: {
                    if planVM.isSaving { ProgressView().tint(.white) } else { Text("Add to Plan") }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(planVM.isSaving)
            }
        }
        .padding(AppTheme.screenPadding)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(AppTheme.surface)
        .feedbackBanner($planVM.feedback)          // errors stay visible above the sheet
    }

    private func add() async {
        let added = await planVM.addQuizToPlan(title: quiz.title, dueDate: quiz.dueDate, minutes: quiz.minutes,
                                               weekdayIndex: weekdayIndex, addRevision: addRevision)
        guard added else { return }

        if remindMe {
            let service = NotificationService.shared
            if await service.requestAuthorizationIfNeeded() {
                await service.setHourBeforeReminder(for: quiz, enabled: true)
            } else {
                planVM.feedback = FeedbackMessage(kind: .info, title: "Reminder not set",
                                                  subtitle: "Turn on notifications in Settings to get it.")
            }
        }
        dismiss()
    }
}
