//
//  AssignMaterialView.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 11/12/2026.
//


//
//  AssignMaterialView.swift
//  StudyVerse
//
//  Tutor: choose what students in the channel can open (PDF text, summary,
//  notes, flashcards), from when, and whether to notify them.
//  The quiz is assigned separately (AssignQuizView) because it has dates.
//

import SwiftUI

struct AssignMaterialView: View {
    @Bindable var viewModel: LessonMaterialViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var sharing = MaterialSharing()
    @State private var visibleLater = false
    @State private var visibleFrom = Date()
    @State private var notifyStudents = true
    @State private var didLoad = false

    private var material: MaterialModel? { viewModel.material }
    private var isUpdate: Bool { !(material?.sharing?.isEmpty ?? true) }
    private var studentCount: Int {
        viewModel.channelVM.members.isEmpty ? viewModel.channel.memberCount : viewModel.channelVM.members.count
    }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: isUpdate ? "Edit Assignment" : "Assign Material")

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    if let material { fileCard(material) }
                    if isUpdate, let material { assignedCard(material) }

                    sectionLabel("What to share")
                    VStack(spacing: 8) {
                        shareRow("Original PDF text", "Students can read the text from the PDF",
                                 isOn: $sharing.originalText, available: material?.hasText == true)
                        shareRow("Summary", "AI-generated, reviewed by you",
                                 isOn: $sharing.summary, available: material?.has(.summary) == true)
                        shareRow("Notes", material.map { "\($0.count(of: .notes)) structured notes" } ?? "",
                                 isOn: $sharing.notes, available: material?.has(.notes) == true)
                        shareRow("Flashcards", material.map { "\($0.count(of: .flashcards)) cards" } ?? "",
                                 isOn: $sharing.flashcards, available: material?.has(.flashcards) == true)
                    }

                    sectionLabel("Share with")
                    infoRow(viewModel.channel.name, "\(studentCount) student\(studentCount == 1 ? "" : "s")")

                    sectionLabel("Availability")
                    VStack(spacing: 8) {
                        Toggle("Visible from now", isOn: Binding(get: { !visibleLater }, set: { visibleLater = !$0 }))
                            .channelSettingRow()
                        if visibleLater {
                            DatePicker("Visible from", selection: $visibleFrom, in: Date()...,
                                       displayedComponents: [.date, .hourAndMinute])
                                .channelSettingRow()
                        }
                        Toggle("Notify students", isOn: $notifyStudents)
                            .channelSettingRow()
                    }

                    PrimaryButton(title: sharing.isEmpty && isUpdate ? "Hide from Students"
                                        : (isUpdate ? "Save Changes" : "Assign Material"),
                                  isLoading: viewModel.isSaving) {
                        Task {
                            let date = visibleLater ? visibleFrom : Date()
                            if await viewModel.share(sharing, visibleFrom: date, notifyStudents: notifyStudents) {
                                dismiss()
                            }
                        }
                    }
                    .disabled(sharing.isEmpty && !isUpdate)
                    .padding(.top, 8)
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, 8)
                .padding(.bottom, 24)
            }
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()
        .onAppear(perform: load)
    }

    private func load() {
        guard !didLoad, let material else { return }
        didLoad = true
        if let current = material.sharing, !current.isEmpty {
            sharing = current
        } else {
            // First time: share everything that was generated.
            sharing = MaterialSharing(originalText: material.hasText,
                                      notes: material.has(.notes),
                                      summary: material.has(.summary),
                                      flashcards: material.has(.flashcards))
        }
        if let from = material.visibleFrom, from > Date() {
            visibleLater = true
            visibleFrom = from
        }
    }

    // MARK: - Pieces

    private func fileCard(_ material: MaterialModel) -> some View {
        HStack(spacing: 12) {
            Text("PDF")
                .font(.caption2.weight(.bold))
                .foregroundStyle(AppTheme.primary)
                .frame(width: 44, height: 44)
                .background(AppTheme.surface.opacity(0.8), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(material.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text([material.fileName, material.pageCount.map { "\($0) pages" }].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// Shown when the material is already assigned: what students see now, and since when.
    private func assignedCard(_ material: MaterialModel) -> some View {
        let shared = material.sharedChips.filter { $0 != "Quiz" }.joined(separator: ", ")
        let when: String = {
            guard let from = material.visibleFrom else { return "Visible to students" }
            return from > Date()
                ? "Visible from \(from.formatted(date: .abbreviated, time: .shortened))"
                : "Visible since \(from.formatted(date: .abbreviated, time: .shortened))"
        }()
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(AppTheme.success)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Assigned to \(viewModel.channel.name)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text("\(shared) · \(when)")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
                Text("Change what's shared below, or turn everything off to hide it.")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(AppTheme.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private func shareRow(_ title: String, _ detail: String, isOn: Binding<Bool>, available: Bool) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(available ? detail : "Not generated")
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Image(systemName: isOn.wrappedValue && available ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isOn.wrappedValue && available ? AppTheme.primary : AppTheme.textSecondary.opacity(0.6))
            }
            .padding(14)
            .frame(minHeight: AppTheme.minTapSize)
            .background(isOn.wrappedValue && available ? AppTheme.card : AppTheme.surface.opacity(0.7),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!available)
        .opacity(available ? 1 : 0.6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn.wrappedValue && available ? .isSelected : [])
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
            Spacer()
            Text(value)
                .font(.caption)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(14)
        .frame(minHeight: AppTheme.minTapSize)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// A setting row on the teal card (used for toggles and date pickers).
    func channelSettingRow() -> some View {
        self
            .font(.subheadline.weight(.bold))
            .foregroundStyle(AppTheme.textPrimary)
            .tint(AppTheme.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: AppTheme.minTapSize)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}