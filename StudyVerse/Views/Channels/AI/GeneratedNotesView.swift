//
//  GeneratedNotesView.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 18/12/2026.
//


//
//  GeneratedNotesView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf (Sprint 3)
//
//  The notes Gemini generated from a PDF.
//  - Tutor (GeneratedMaterialView): read, or edit when isEditing is on.
//  - Student (StudentMaterialView): read only.
//  Each section can be collapsed, and "Collapse all / Expand all" helps with
//  long chapters.
//

import SwiftUI

struct GeneratedNotesView: View {
    @Binding var notes: [NoteSection]
    var isEditing = false

    @State private var collapsed: Set<String> = []

    private var allCollapsed: Bool { !notes.isEmpty && collapsed.count == notes.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CourseInfoChip(text: "AI generated · \(notes.count) note\(notes.count == 1 ? "" : "s")", style: .yellow)
                Spacer()
                if isEditing {
                    CourseInfoChip(text: "Editing", style: .dark)
                } else if notes.count > 1 {
                    Button(allCollapsed ? "Expand all" : "Collapse all") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            collapsed = allCollapsed ? [] : Set(notes.map(\.id))
                        }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.primary)
                    .frame(minHeight: AppTheme.minTapSize)
                }
            }

            if isEditing {
                NotesEditor(notes: $notes)
            } else if notes.isEmpty {
                EmptyStateCard(systemImage: "doc.text", title: "No notes",
                               message: "There are no notes for this material.")
            } else {
                VStack(spacing: 10) {
                    ForEach(notes) { section in
                        sectionCard(section)
                    }
                }
            }
        }
    }

    private func sectionCard(_ section: NoteSection) -> some View {
        let isOpen = !collapsed.contains(section.id)
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    if isOpen { collapsed.insert(section.id) } else { collapsed.remove(section.id) }
                }
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    Text(section.heading)
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Text("\(section.points.count)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.textSecondary)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(AppTheme.primary)
                        .rotationEffect(.degrees(isOpen ? 0 : -90))
                }
                .frame(minHeight: AppTheme.minTapSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
            .accessibilityHint(isOpen ? "Hides the points" : "Shows the points")

            if isOpen {
                ForEach(Array(section.points.enumerated()), id: \.offset) { _, point in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").accessibilityHidden(true)
                        Text(point).fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textPrimary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

#Preview {
    ScrollView {
        GeneratedNotesView(notes: .constant([
            NoteSection(heading: "Normalization", points: ["Removes redundancy by splitting data into related tables.",
                                                          "1NF, 2NF and 3NF each remove a different kind of dependency."]),
            NoteSection(heading: "Keys", points: ["A primary key uniquely identifies each row.",
                                                 "A foreign key links a row to another table."])
        ]))
        .padding()
    }
    .studyverseBackground()
}