//
//  AssignQuizView.swift
//  StudyVerse
//
//  Tutor: schedule the generated quiz for the channel. Saves a QuizModel to
//  channels/{channelId}/quizzes/{quizId}; students open it from the material
//  and play it with the quiz screens (QuizDetailsView and the rest).
//
//  "Start now" opens the quiz straight away; "Schedule" picks a start date.
//  Preview and Results are on the material's Quiz tab (GeneratedMaterialView).
//

import SwiftUI

struct AssignQuizView: View {
    @Bindable var viewModel: LessonMaterialViewModel
    @Environment(\.dismiss) private var dismiss

    enum StartMode: Hashable {
        case now, schedule
        var title: String { self == .now ? "Start now" : "Schedule" }
    }

    @State private var title = ""
    @State private var instructions = ""
    @State private var startMode: StartMode = .now
    @State private var start = AssignQuizView.nextHour()
    @State private var end = Date().addingTimeInterval(3 * 86_400)
    @State private var secondsPerQuestion = 30
    @State private var hintCost = 5
    @State private var notifyStudents = true
    @State private var confirmsRemove = false
    @State private var didLoad = false

    private var material: MaterialModel? { viewModel.material }
    private var quiz: QuizModel? { viewModel.quiz }
    private var questionCount: Int { material?.count(of: .quiz) ?? 0 }

    /// An assigned quiz that has already opened keeps its real start date.
    private var openedAt: Date? {
        guard let opened = quiz?.startDate, opened <= Date() else { return nil }
        return opened
    }

    /// The start that will be saved.
    private var effectiveStart: Date {
        startMode == .now ? (openedAt ?? Date()) : start
    }

    static let defaultInstructions = "Answer each question before the timer runs out. You can use hints, but each one costs coins. Your score is saved when the quiz ends and sent to your tutor."

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: quiz == nil ? "Assign Quiz" : "Quiz Settings")

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    if let quiz {
                        statusCard(quiz)
                    }

                    InputField(label: "Quiz title", placeholder: "e.g. Chapter 4 Quiz",
                               text: $title, capitalization: .sentences)

                    HStack(spacing: 10) {
                        fact("\(questionCount)", "Questions")
                        fact("\(secondsPerQuestion) sec", "Each")
                        fact("\(hintCost)", "Coins / hint")
                    }

                    sectionLabel("When")
                    PillSwitch(options: [StartMode.now, .schedule], selection: $startMode) { $0.title }

                    VStack(spacing: 8) {
                        if startMode == .now {
                            Label(openedAt.map { "Open since \($0.formatted(date: .abbreviated, time: .shortened))" }
                                  ?? "Opens as soon as you assign it",
                                  systemImage: "bolt.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize, alignment: .leading)
                                .padding(.horizontal, 14)
                                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else {
                            DatePicker("Starts", selection: $start, in: Date()...,
                                       displayedComponents: [.date, .hourAndMinute])
                                .channelSettingRow()
                        }
                        DatePicker("Ends", selection: $end, in: effectiveStart.addingTimeInterval(60)...,
                                   displayedComponents: [.date, .hourAndMinute])
                            .channelSettingRow()
                    }

                    sectionLabel("Settings")
                    VStack(spacing: 8) {
                        Stepper("Time per question: \(secondsPerQuestion) sec", value: $secondsPerQuestion, in: 10...120, step: 5)
                            .channelSettingRow()
                        Stepper("Hint cost: \(hintCost) coin\(hintCost == 1 ? "" : "s")", value: $hintCost, in: 0...20)
                            .channelSettingRow()
                        Toggle("Notify students", isOn: $notifyStudents)
                            .channelSettingRow()
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Instructions")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        EditorField(label: "Instructions", text: $instructions, minHeight: 100)
                    }
                    .padding(14)
                    .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    PrimaryButton(title: buttonTitle, isLoading: viewModel.isSaving) {
                        Task {
                            let ok = await viewModel.assignQuiz(title: title, instructions: instructions,
                                                                start: effectiveStart, end: end,
                                                                secondsPerQuestion: secondsPerQuestion,
                                                                hintCost: hintCost,
                                                                notifyStudents: notifyStudents)
                            if ok { dismiss() }
                        }
                    }
                    .disabled(questionCount == 0)
                    .padding(.top, 4)

                    if quiz != nil {
                        SecondaryButton(title: "Remove from Channel", isOutline: true) { confirmsRemove = true }
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()
        .onAppear(perform: load)
        .onChange(of: start) { _, newStart in
            if startMode == .schedule, end <= newStart { end = newStart.addingTimeInterval(86_400) }
        }
        .onChange(of: startMode) { _, _ in
            if end <= effectiveStart { end = effectiveStart.addingTimeInterval(86_400) }
        }
        .alert("Remove this quiz from the channel?", isPresented: $confirmsRemove) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) {
                Task {
                    await viewModel.unassignQuiz()
                    dismiss()
                }
            }
        } message: {
            Text("Students won't see it anymore. The generated questions stay here so you can assign it again.")
        }
    }

    private var buttonTitle: String {
        if quiz != nil { return "Save Changes" }
        return startMode == .now ? "Assign & Start Now" : "Schedule Quiz"
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let quiz {
            title = quiz.title
            instructions = quiz.instructions
            if let quizStart = quiz.startDate, quizStart > Date() {
                startMode = .schedule
                start = quizStart
            } else {
                startMode = .now           // already open
            }
            end = quiz.endDate ?? end
            secondsPerQuestion = quiz.secondsPerQuestion
            hintCost = quiz.hintCost
            notifyStudents = false
        } else {
            title = material.map { "\($0.title) Quiz" } ?? ""
            instructions = Self.defaultInstructions
        }
    }

    /// The next full hour, e.g. 14:20 -> 15:00.
    static func nextHour(from date: Date = Date()) -> Date {
        let calendar = Calendar.current
        let hour = calendar.dateInterval(of: .hour, for: date)?.start ?? date
        return hour.addingTimeInterval(3_600)
    }

    /// Already assigned: its status and dates (Preview and Results are on the Quiz tab).
    private func statusCard(_ quiz: QuizModel) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(AppTheme.success)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Assigned to \(viewModel.channel.name) · \(quiz.status().label)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(quiz.scheduleText())
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(AppTheme.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.headline).foregroundStyle(AppTheme.textPrimary)
            Text(label).font(.caption2).foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
