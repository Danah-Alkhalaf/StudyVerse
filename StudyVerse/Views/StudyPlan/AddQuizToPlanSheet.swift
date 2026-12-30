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
    @State private var day: Date
    @State private var addRevision = true
    @State private var remindMe: Bool

    init(quiz: QuizReminder, planVM: StudyPlanViewModel, remind: Bool) {
        self.quiz = quiz
        _planVM = ObservedObject(wrappedValue: planVM)
        self.remind = remind
        _remindMe = State(initialValue: remind)
        _day = State(initialValue: max(quiz.dueDate, .now))
    }

    /// Today up to the due date.
    private var dayRange: ClosedRange<Date> {
        let today = Calendar.current.startOfDay(for: .now)
        return today...max(quiz.dueDate, .now)
    }
    /// A revision the day before only fits if the quiz isn't today.
    private var canAddRevision: Bool { !Calendar.current.isDateInToday(day) }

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

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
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

                    DatePicker(selection: $day, in: dayRange, displayedComponents: .date) {
                        Text("Do the quiz on").font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
                    }
                    .tint(AppTheme.primary)
                    .frame(minHeight: AppTheme.minTapSize)

                    Toggle(isOn: $addRevision) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Add a revision session the day before").font(.subheadline.weight(.semibold))
                            Text("20 min of flashcards").font(.caption).foregroundStyle(AppTheme.textSecondary)
                        }
                        .foregroundStyle(AppTheme.textPrimary)
                    }
                    .tint(AppTheme.primary)
                    .disabled(!canAddRevision)
                    .opacity(canAddRevision ? 1 : 0.5)

                    Toggle(isOn: $remindMe) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Remind me 1 hour before").font(.subheadline.weight(.semibold))
                            Text(reminderTimeText).font(.caption).foregroundStyle(AppTheme.textSecondary)
                        }
                        .foregroundStyle(AppTheme.textPrimary)
                    }
                    .tint(AppTheme.primary)
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)      // only scrolls when it doesn't fit (small phone, large text)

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
                                               on: day, addRevision: addRevision && canAddRevision)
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
