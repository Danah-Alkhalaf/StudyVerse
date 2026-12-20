//
//  AssignQuizView.swift
//  StudyVerse
//
//  Tutor: schedule the generated quiz for the channel. Saves a QuizModel to
//  channels/{channelId}/quizzes/{quizId}; students open it from the material
//  and play it with the quiz screens (QuizDetailsView and the rest).
//

import SwiftUI

struct AssignQuizView: View {
    @Bindable var viewModel: LessonMaterialViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var instructions = ""
    @State private var start = AssignQuizView.nextHour()
    @State private var end = AssignQuizView.nextHour().addingTimeInterval(3 * 86_400)
    @State private var secondsPerQuestion = 30
    @State private var hintCost = 5
    @State private var notifyStudents = true
    @State private var confirmsRemove = false
    @State private var didLoad = false
    @State private var showsPreview = false
    @State private var showsResults = false

    private var material: MaterialModel? { viewModel.material }
    private var quiz: QuizModel? { viewModel.quiz }
    private var questionCount: Int { material?.count(of: .quiz) ?? 0 }

    static let defaultInstructions = "Answer each question before the timer runs out. You can use hints, but each one costs coins. Your score is saved when the quiz ends and sent to your tutor."

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: quiz == nil ? "Assign Quiz" : "Quiz Settings")

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    InputField(label: "Quiz title", placeholder: "e.g. Chapter 4 Quiz",
                               text: $title, capitalization: .sentences)

                    if let quiz {
                        statusCard(quiz)
                    }

                    HStack(spacing: 10) {
                        fact("\(questionCount)", "Questions")
                        fact("\(secondsPerQuestion) sec", "Each")
                        fact("\(hintCost)", "Coins / hint")
                    }

                    VStack(spacing: 8) {
                        DatePicker("Starts", selection: $start, displayedComponents: [.date, .hourAndMinute])
                            .channelSettingRow()
                        DatePicker("Ends", selection: $end, in: start..., displayedComponents: [.date, .hourAndMinute])
                            .channelSettingRow()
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

                    PrimaryButton(title: quiz == nil ? "Assign Quiz" : "Update Quiz", isLoading: viewModel.isSaving) {
                        Task {
                            let ok = await viewModel.assignQuiz(title: title, instructions: instructions,
                                                                start: start, end: end,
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
        // The preview opens full screen, so the tab bar can't cover its button.
        .fullScreenCover(isPresented: $showsPreview) {
            if let quiz = viewModel.quiz {
                NavigationStack {
                    QuizDetailsView(quiz: quiz, channelName: viewModel.channel.name,
                                    tutorName: viewModel.channel.tutorName, canStart: false)
                        .navigationBarBackButtonHidden(true)
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
        }
        // Noor's results screen: who submitted, scores and the hardest questions.
        .navigationDestination(isPresented: $showsResults) {
            if let quiz = viewModel.quiz {
                ChannelQuizResultsView(quiz: quiz, channel: viewModel.channel,
                                       members: viewModel.channelVM.members)
            }
        }
        .onAppear(perform: load)
        .onChange(of: start) { _, newStart in
            if end <= newStart { end = newStart.addingTimeInterval(86_400) }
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

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let quiz {
            title = quiz.title
            instructions = quiz.instructions
            start = quiz.startDate ?? start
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

    private func statusCard(_ quiz: QuizModel) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(quiz.status().label)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(quiz.scheduleText())
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                Button {
                    showsResults = true
                } label: {
                    Text("Results")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 32)
                        .background(AppTheme.primary, in: Capsule())
                }
                Button {
                    showsPreview = true
                } label: {
                    Text("Preview as student")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.primary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 32)
                        .overlay(Capsule().stroke(AppTheme.primary, lineWidth: 1.5))
                }
            }
        }
        .padding(14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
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
