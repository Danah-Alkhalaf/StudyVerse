//
//  GeneratedSummaryView.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 18/12/2026.
//


//
//  GeneratedSummaryView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf (Sprint 3)
//
//  The summary Gemini generated from a PDF: Overview, Key Takeaways and
//  Exam Focus, with an estimated reading time.
//  - Tutor (GeneratedMaterialView): read, or edit when isEditing is on.
//  - Student (StudentMaterialView): read only.
//

import SwiftUI

struct GeneratedSummaryView: View {
    @Binding var summary: [SummarySection]
    var isEditing = false

    /// About 200 words a minute, at least 1 minute.
    private var readingMinutes: Int {
        let words = summary.reduce(0) { $0 + $1.text.split(whereSeparator: \.isWhitespace).count }
        return max(1, Int((Double(words) / 200).rounded(.up)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CourseInfoChip(text: "AI generated summary", style: .yellow)
                Spacer()
                if isEditing {
                    CourseInfoChip(text: "Editing", style: .dark)
                } else if !summary.isEmpty {
                    Label("\(readingMinutes) min read", systemImage: "clock")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            if isEditing {
                SummaryEditor(summary: $summary)
            } else if summary.isEmpty {
                EmptyStateCard(systemImage: "text.alignleft", title: "No summary",
                               message: "There is no summary for this material.")
            } else {
                VStack(spacing: 10) {
                    ForEach(summary) { section in
                        VStack(alignment: .leading, spacing: 8) {
                            Label(section.label.uppercased(), systemImage: icon(for: section.label))
                                .font(.caption2.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(AppTheme.textSecondary)
                            Text(section.text)
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private func icon(for label: String) -> String {
        switch label.uppercased() {
        case "OVERVIEW":      return "eye"
        case "KEY TAKEAWAYS": return "key"
        case "EXAM FOCUS":    return "target"
        default:              return "text.alignleft"
        }
    }
}

#Preview {
    ScrollView {
        GeneratedSummaryView(summary: .constant([
            SummarySection(label: "OVERVIEW", text: "A relational database stores data in tables linked by keys."),
            SummarySection(label: "KEY TAKEAWAYS", text: "Normalization splits data into focused tables. Joins combine them at query time."),
            SummarySection(label: "EXAM FOCUS", text: "Know the three normal forms and the difference between INNER and LEFT joins.")
        ]))
        .padding()
    }
    .studyverseBackground()
}