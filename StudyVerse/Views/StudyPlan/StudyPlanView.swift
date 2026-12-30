//
//  StudyPlanView.swift
//  StudyVerse
//
//  Branch: feature/study-plan
//  Owner: Fatima Hajeeh
//
//  States: loading, error, empty ("No plan yet"), active (goal, week strip, quests).
//  Up to 3 plans: chips at the top switch between them. Tapping a quest opens it (QuestSheet).
//  The "+" opens the Add Study Session sheet, "Edit Goal" opens the edit form,
//  and deleting asks for confirmation first.
//

import SwiftUI

struct StudyPlanView: View {
    @StateObject private var viewModel: StudyPlanViewModel
    @State private var showCreate = false
    @State private var showEdit = false
    @State private var showAddSession = false
    @State private var showDeleteAlert = false
    @State private var openedQuest: StudyTask?

    init(viewModel: StudyPlanViewModel? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel ?? StudyPlanViewModel())
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScreenHeader(title: "Study Plan") {
                    if viewModel.plan != nil {
                        HeaderCircleButton(systemImage: "plus", label: "Add study session") { showAddSession = true }
                    }
                }
                content
            }
            .studyverseBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showCreate) {
                CreatePlanView(mode: .create, viewModel: viewModel)
            }
            .navigationDestination(isPresented: $showEdit) {
                CreatePlanView(mode: .edit, viewModel: viewModel, onDelete: requestDelete)
            }
            .sheet(isPresented: $showAddSession) { AddSessionSheet(viewModel: viewModel) }
            .sheet(item: $openedQuest) { QuestSheet(task: $0, viewModel: viewModel) }
            .alert("Delete this plan?", isPresented: $showDeleteAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Delete Plan", role: .destructive) { Task { await viewModel.deletePlan() } }
            } message: {
                Text("Your quests in this plan will be removed. This cannot be undone.")
            }
        }
        .feedbackBanner($viewModel.feedback)
        .task { await viewModel.load() }
        .onReceive(NotificationCenter.default.publisher(for: .studyPlanChanged)) { _ in
            Task { await viewModel.load(showSpinner: false) }
        }
    }

    /// Wait for the edit screen to finish closing, then ask.
    private func requestDelete() {
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            showDeleteAlert = true
        }
    }

    // MARK: States

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            Spacer(); ProgressView("Loading your plan…").tint(AppTheme.primary); Spacer()

        case .failed(let message):
            Spacer()
            EmptyStateCard(systemImage: "wifi.exclamationmark", title: "Something went wrong", message: message) {
                Button("Try Again") { Task { await viewModel.load() } }.buttonStyle(PrimaryButtonStyle())
            }
            .padding(.horizontal, AppTheme.screenPadding)
            Spacer()

        case .empty:
            emptyState

        case .active:
            if let plan = viewModel.plan { activeContent(plan) }
        }
    }

    private var emptyState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                EmptyStateCard(systemImage: "calendar.badge.checkmark",
                               title: "No plan yet",
                               message: "Create a plan and Studyverse will spread your summaries, flashcards and mistake reviews across the days before your goal.") {
                    Button("Create Study Plan") { showCreate = true }
                        .buttonStyle(PrimaryButtonStyle())
                }

                Text("How it works")
                    .font(.title3.bold())
                    .foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                let steps = ["Pick your study material", "Set a goal date and study days", "Get daily quests that earn XP"]
                VStack(spacing: 0) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(spacing: 12) {
                            Text("\(index + 1)")
                                .font(.footnote.bold())
                                .foregroundStyle(AppTheme.primary)
                                .frame(width: 28, height: 28)
                                .background(AppTheme.surface, in: Circle())
                            Text(step).font(.subheadline).foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                        }
                        .padding(.vertical, 10)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Step \(index + 1): \(step)")
                        if index < steps.count - 1 { Divider().overlay(AppTheme.surface.opacity(0.7)) }
                    }
                }
                .cardStyle(padding: 14)
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 88)                        // so the last item scrolls clear of the pet button
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Active plan

    private func activeContent(_ plan: StudyPlan) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                planPicker(plan)
                goalCard(plan)
                weekHeader
                weekStrip
                quests
                tipCard
            }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 88)                        // so the last item scrolls clear of the pet button
        }
        .scrollIndicators(.hidden)
        .refreshable { await viewModel.load() }
    }

    /// One chip per plan, and "New plan" while there is room.
    private func planPicker(_ current: StudyPlan) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(viewModel.plans, id: \.key) { plan in
                    let isSelected = plan.key == current.key
                    planChip(plan.goalName, isSelected: isSelected) { viewModel.select(plan) }
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
                if viewModel.canAddPlan {
                    planChip("+ New plan", isSelected: false) { showCreate = true }
                        .accessibilityLabel("New plan")
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()           // chips slide to the screen edge instead of being cut off
    }

    private func planChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(isSelected ? Color.white : AppTheme.primary)
                .padding(.horizontal, 16)
                .frame(minHeight: AppTheme.minTapSize)
                .background(isSelected ? AppTheme.primary : AppTheme.card, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func goalCard(_ plan: StudyPlan) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Goal").font(.caption).foregroundStyle(AppTheme.textSecondary)
                    Text("\(plan.goalName) · \(plan.goalDate.formatted(.dateTime.day().month(.abbreviated)))")
                        .font(.title2.bold())
                }
                Spacer()
                Chip(text: plan.daysLeftText)
            }
            XPBar(progress: Double(viewModel.percentComplete) / 100)
            HStack {
                Text("\(viewModel.percentComplete)% complete · \(plan.studyDaysPerWeek) study days per week")
                    .font(.footnote).foregroundStyle(AppTheme.textSecondary)
                Spacer()
                Button { showEdit = true } label: {
                    Text("Edit Goal").font(.footnote.weight(.semibold)).underline()
                        .frame(minHeight: AppTheme.minTapSize)
                }
                .foregroundStyle(AppTheme.primary)
            }
        }
        .foregroundStyle(AppTheme.textPrimary)
        .cardStyle()
        .accessibilityElement(children: .contain)
    }

    /// "29 Dec – 4 Jan" with previous / next week.
    private var weekHeader: some View {
        HStack {
            weekButton("chevron.backward", label: "Previous week", by: -1)
            Spacer()
            if let first = viewModel.weekDates.first, let last = viewModel.weekDates.last {
                Text("\(first.formatted(.dateTime.day().month(.abbreviated))) – \(last.formatted(.dateTime.day().month(.abbreviated)))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
            }
            Spacer()
            weekButton("chevron.forward", label: "Next week", by: 1)
        }
    }

    private func weekButton(_ icon: String, label: String, by weeks: Int) -> some View {
        Button { viewModel.moveWeek(by: weeks) } label: {
            Image(systemName: icon)
                .font(.footnote.bold())
                .foregroundStyle(AppTheme.primary)
                .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var weekStrip: some View {
        HStack(spacing: 0) {
            ForEach(viewModel.weekDates, id: \.self) { date in
                let isSelected = Calendar.current.isDate(date, inSameDayAs: viewModel.selectedDate)
                let planned = viewModel.hasTasks(on: date)
                Button { viewModel.selectedDate = date } label: {
                    VStack(spacing: 4) {
                        Text(date.formatted(.dateTime.weekday(.narrow)))
                            .font(.caption).foregroundStyle(AppTheme.textSecondary)
                        Text(date.formatted(.dateTime.day()))
                            .font(.headline)
                            .foregroundStyle(isSelected ? Color.white : AppTheme.primary)
                            .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                            .background(isSelected ? AppTheme.primary : AppTheme.card, in: Circle())
                        Circle()
                            .fill(planned ? AppTheme.primary : Color.clear)
                            .overlay(Circle().strokeBorder(AppTheme.primary, lineWidth: planned ? 0 : 1))
                            .frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).day().month()))
                .accessibilityValue(planned ? "Has quests" : "Rest day")
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }

    private var quests: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(viewModel.isSelectedToday ? "Today's Quests"
                     : "Quests · \(viewModel.selectedDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))")
                    .font(.title3.bold())
                    .foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if !viewModel.selectedTasks.isEmpty {
                    Text("\(viewModel.doneCount) of \(viewModel.selectedTasks.count) done")
                        .font(.footnote).foregroundStyle(AppTheme.textSecondary)
                }
            }

            if viewModel.selectedTasks.isEmpty {
                EmptyStateCard(systemImage: "moon.zzz", title: "Rest day",
                               message: "No quests planned for this day. Enjoy your break!")
            } else {
                VStack(spacing: 0) {
                    let list = viewModel.selectedTasks
                    ForEach(Array(list.enumerated()), id: \.offset) { index, task in
                        QuestRow(task: task, onOpen: { openedQuest = task }) { Task { await viewModel.complete(task) } }
                        if index < list.count - 1 { Divider().overlay(AppTheme.surface.opacity(0.7)) }
                    }
                }
                .cardStyle(padding: 12)
            }
        }
    }

    private var tipCard: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(systemImage: "bolt", tint: AppTheme.coin)
            VStack(alignment: .leading, spacing: 2) {
                Text("Finish all daily quests: +50 bonus XP")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
                Text("Study every day to keep your streak. Missing a day resets it.")
                    .font(.footnote).foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .cardStyle()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Quest row

struct QuestRow: View {
    let task: StudyTask
    var onOpen: () -> Void = {}         // tap the text: do the quest
    let action: () -> Void              // tap the box: tick it

    var body: some View {
        HStack(spacing: 4) {
            Button(action: action) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(task.isDone ? AppTheme.primary : AppTheme.cardInner)
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(AppTheme.primary.opacity(task.isDone ? 0 : 0.6), lineWidth: 1.5)
                    if task.isDone {
                        Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(.white)
                    }
                }
                .frame(width: 28, height: 28)
                .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(task.isDone)
            .accessibilityLabel("\(task.title), \(task.kind.title), \(task.minutes) minutes, \(task.xpReward) XP")
            .accessibilityValue(task.isDone ? "Completed" : "Not completed")
            .accessibilityHint(task.isDone ? "" : "Double tap to mark as done")

            Button(action: onOpen) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                        Text("\(task.kind.title) · \(task.minutes) min").font(.caption).foregroundStyle(AppTheme.textSecondary)
                    }
                    .foregroundStyle(AppTheme.textPrimary)
                    Spacer(minLength: 0)
                    Text("+\(task.xpReward) XP").font(.subheadline.bold()).foregroundStyle(AppTheme.accent)
                    Image(systemName: "chevron.forward").font(.caption.bold()).foregroundStyle(AppTheme.primary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Open \(task.title)")
            .accessibilityAddTraits(.isButton)
        }
        .padding(.vertical, 2)
    }
}

#Preview("Active plan") {
    StudyPlanView(viewModel: StudyPlanViewModel(plan: .preview, tasks: StudyTask.samples, preview: true))
}

#Preview("No plan yet") {
    StudyPlanView(viewModel: StudyPlanViewModel(preview: true))
}
