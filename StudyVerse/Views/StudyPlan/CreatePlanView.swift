//
//  CreatePlanView.swift
//  StudyVerse
//
//  Branch: feature/study-plan
//  Owner: Fatima Hajeeh
//
//  One form for both "Create Plan" and "Edit Goal".
//  Validation: material required, goal name required, goal date must be in the
//  future (red border + message, button disabled until fixed).
//

import SwiftUI

struct CreatePlanView: View {
    enum Mode { case create, edit }

    let mode: Mode
    @ObservedObject var viewModel: StudyPlanViewModel
    var onDelete: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @State private var draft: PlanDraft
    @State private var nameTouched = false
    @FocusState private var nameFocused: Bool

    init(mode: Mode, viewModel: StudyPlanViewModel, onDelete: @escaping () -> Void = {}) {
        self.mode = mode
        _viewModel = ObservedObject(wrappedValue: viewModel)
        self.onDelete = onDelete
        if mode == .edit, let plan = viewModel.plan {
            _draft = State(initialValue: PlanDraft(plan: plan))
        } else {
            _draft = State(initialValue: PlanDraft(materialName: viewModel.materials.first ?? ""))
        }
    }

    private var nameError: Bool { nameTouched && draft.trimmedName.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: mode == .create ? "Create Plan" : "Edit Goal", showsBack: true, onBack: { dismiss() })

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    materialField
                    nameField
                    dateField
                    daysPicker
                    minutesPicker
                    if mode == .edit { editInfo } else { previewCard }
                    actions
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.bottom, 88)                    // so the last item scrolls clear of the pet button
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .studyverseBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Fields

    private func label(_ text: String) -> some View {
        Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
    }

    private func fieldBox<Content: View>(error: Bool = false, @ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 14)
            .frame(minHeight: 56)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(error ? AppTheme.error : AppTheme.navEnd, lineWidth: 1.5)
            }
    }

    private func errorText(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.circle")
            .font(.footnote)
            .foregroundStyle(AppTheme.error)
    }

    private var materialField: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Study material")
            if viewModel.materials.isEmpty && draft.materialName.isEmpty {
                fieldBox(error: true) {
                    HStack(spacing: 12) {
                        IconBadge(systemImage: "doc.text")
                        Text("No study material yet").font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                        Spacer()
                    }
                }
                errorText("Upload a PDF in one of your courses first.")
            } else {
                Menu {
                    ForEach(viewModel.materials, id: \.self) { name in
                        Button(name) { draft.materialName = name }
                    }
                } label: {
                    fieldBox {
                        HStack(spacing: 12) {
                            IconBadge(systemImage: "doc.text")
                            VStack(alignment: .leading, spacing: 0) {
                                Text(draft.materialName.isEmpty ? "Choose study material" : draft.materialName)
                                    .font(.headline).lineLimit(1)
                                Text(draft.materialName.isEmpty ? "None selected" : "1 selected").font(.caption)
                                    .foregroundStyle(AppTheme.textSecondary)
                            }
                            .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.down").font(.footnote.bold()).foregroundStyle(AppTheme.primary)
                        }
                    }
                }
                .accessibilityLabel("Study material")
                .accessibilityValue(draft.materialName.isEmpty ? "None selected" : draft.materialName)
            }
        }
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Goal name")
            fieldBox(error: nameError) {
                TextField("e.g. Final Exam", text: $draft.goalName)
                    .font(.body)
                    .foregroundStyle(AppTheme.textPrimary)
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .textInputAutocapitalization(.words)
            }
            .onChange(of: nameFocused) { _, focused in if !focused { nameTouched = true } }
            .onChange(of: draft.goalName) { _, new in
                if new.count > 40 { draft.goalName = String(new.prefix(40)) }
            }
            if nameError { errorText("Enter a goal name") }
        }
    }

    private var dateField: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Goal date")
            fieldBox(error: !draft.isDateValid) {
                HStack {
                    DatePicker("Goal date", selection: $draft.goalDate, displayedComponents: .date)
                        .labelsHidden()
                        .tint(AppTheme.primary)
                    Spacer()
                    Image(systemName: "calendar").foregroundStyle(AppTheme.primary).accessibilityHidden(true)
                }
            }
            if !draft.isDateValid { errorText("Choose a date in the future") }
        }
    }

    private var daysPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Study days per week")
            HStack(spacing: 0) {
                ForEach(1...7, id: \.self) { n in
                    OptionCircle(title: "\(n)", accessibilityName: "\(n) study \(n == 1 ? "day" : "days") per week",
                                 isSelected: draft.studyDaysPerWeek == n) { draft.studyDaysPerWeek = n }
                    if n < 7 { Spacer(minLength: 0) }
                }
            }
        }
    }

    private var minutesPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Time per day")
            HStack(spacing: 10) {
                ForEach([15, 30, 45, 60], id: \.self) { minutes in
                    OptionChip(title: "\(minutes) min", isSelected: draft.minutesPerDay == minutes) {
                        draft.minutesPerDay = minutes
                    }
                }
            }
        }
    }

    // MARK: Info + actions

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 2) {
            if draft.isDateValid {
                Text("Plan preview").font(.caption).foregroundStyle(AppTheme.textSecondary)
                Text(draft.previewText).font(.headline).foregroundStyle(AppTheme.textPrimary)
            } else {
                Text("Fix the goal date to see your plan preview.")
                    .font(.subheadline).foregroundStyle(AppTheme.textPrimary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(padding: 14)
        .accessibilityElement(children: .combine)
    }

    private var editInfo: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle").foregroundStyle(AppTheme.primary)
            Text("Changing the goal adjusts the quests that are still to do. Quests you completed stay in your progress.")
                .font(.footnote).foregroundStyle(AppTheme.textPrimary)
        }
        .cardStyle(padding: 14)
        .accessibilityElement(children: .combine)
    }

    private var actions: some View {
        VStack(spacing: 8) {
            Button {
                Task {
                    let saved = mode == .create ? await viewModel.createPlan(draft) : await viewModel.updatePlan(draft)
                    if saved { dismiss() }
                }
            } label: {
                if viewModel.isSaving {
                    ProgressView().tint(.white)
                } else {
                    Text(mode == .create ? "Generate Plan" : "Save Changes")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!draft.isValid || viewModel.isSaving)
            .accessibilityHint(draft.isValid ? "" : "Choose a material, enter a goal name and pick a future date first")

            if mode == .edit {
                Button {
                    dismiss()
                    onDelete()
                } label: {
                    Text("Delete plan")
                        .font(.subheadline.weight(.semibold)).underline()
                        .foregroundStyle(AppTheme.error)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                }
            }
        }
        .padding(.top, 4)
    }
}

#Preview("Create") {
    CreatePlanView(mode: .create,
                   viewModel: StudyPlanViewModel(materials: ["Chapter 3 notes.pdf"], preview: true))
}

#Preview("Edit") {
    CreatePlanView(mode: .edit,
                   viewModel: StudyPlanViewModel(plan: .preview, tasks: StudyTask.samples,
                                                 materials: ["Chapter 3 notes.pdf"], preview: true))
}
