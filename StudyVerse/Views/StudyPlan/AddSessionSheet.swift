//
//  AddSessionSheet.swift
//  StudyVerse
//
//  Branch: feature/study-plan
//  Owner: Fatima Hajeeh
//
//  Bottom sheet: pick a type, a day of this week and a duration.
//

import SwiftUI

struct AddSessionSheet: View {
    @ObservedObject var viewModel: StudyPlanViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var kind: StudyTaskKind = .flashcards
    @State private var weekdayIndex: Int
    @State private var minutes = 20

    private let kinds: [StudyTaskKind] = [.summary, .flashcards, .mistakes, .quiz]
    private let letters = ["M", "T", "W", "T", "F", "S", "S"]
    private let dayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    init(viewModel: StudyPlanViewModel) {
        _viewModel = ObservedObject(wrappedValue: viewModel)
        _weekdayIndex = State(initialValue: (Calendar.current.component(.weekday, from: .now) + 5) % 7)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Add Study Session").font(.title3.bold()).foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.subheadline.bold()).foregroundStyle(AppTheme.primary)
                        .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .accessibilityLabel("Close")
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    section("Type") {
                        HStack(spacing: 8) {
                            ForEach(kinds) { item in
                                OptionChip(title: item.title, isSelected: kind == item) { kind = item }
                            }
                        }
                    }

                    section("Day") {
                        HStack(spacing: 0) {
                            ForEach(0..<7, id: \.self) { index in
                                OptionCircle(title: letters[index], accessibilityName: dayNames[index],
                                             isSelected: weekdayIndex == index) { weekdayIndex = index }
                                if index < 6 { Spacer(minLength: 0) }
                            }
                        }
                    }

                    section("Duration") {
                        HStack(spacing: 10) {
                            ForEach([10, 20, 30], id: \.self) { value in
                                OptionChip(title: "\(value) min", isSelected: minutes == value) { minutes = value }
                            }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)      // only scrolls when it doesn't fit (small phone, large text)

            HStack(spacing: 12) {
                Button("Cancel") { dismiss() }.buttonStyle(SecondaryButtonStyle())
                Button {
                    Task {
                        if await viewModel.addSession(kind: kind, weekdayIndex: weekdayIndex, minutes: minutes) {
                            dismiss()
                        }
                    }
                } label: {
                    if viewModel.isSaving { ProgressView().tint(.white) } else { Text("Add to Plan") }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(viewModel.isSaving)
            }
        }
        .padding(AppTheme.screenPadding)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(AppTheme.surface)
        .feedbackBanner($viewModel.feedback)      // so errors are visible above the sheet
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.textPrimary)
            content()
        }
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        AddSessionSheet(viewModel: StudyPlanViewModel(plan: .preview, tasks: StudyTask.samples, preview: true))
    }
}
