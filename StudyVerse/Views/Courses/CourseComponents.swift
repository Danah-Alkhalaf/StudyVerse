//
//  CourseComponents.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Small pieces shared by the Courses screens: pill switch, back header,
//  course card, progress bar, chips and a wrapping chip layout.
//

import SwiftUI
import UIKit

// MARK: - Colors used only by Courses

enum CourseColors {
    static var doneFill: Color { Color(hex: "#FBEFC4") }       // yellow "Done" / "My upload" chip
    static var codeFill: Color { AppTheme.surface.opacity(0.75) }   // code snippet box
    /// Body text for reading (notes, summary): a darker, calmer shade than the
    /// purple headings, so long text is easier on the eyes.
    static var readingText: Color { Color(light: "#2E2C45", dark: "#DCD9F0") }
}

// MARK: - Pill switch

/// Options in a rounded pill; the selected one gets a white pill that slides.
struct PillSwitch<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String

    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let isOn = option == selection
                Button {
                    withAnimation(.snappy(duration: 0.25)) { selection = option }
                } label: {
                    Text(title(option))
                        .font((options.count > 2 ? Font.footnote : Font.subheadline).weight(isOn ? .bold : .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(isOn ? AppTheme.textPrimary : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                        .background {
                            if isOn {
                                Capsule()
                                    .fill(AppTheme.surface.opacity(0.9))
                                    .shadow(color: AppTheme.primary.opacity(0.08), radius: 6, y: 2)
                                    .matchedGeometryEffect(id: "pill", in: namespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(5)
        .background(AppTheme.card, in: Capsule())
    }
}

// MARK: - Header with a back button

struct CourseBackHeader: View {
    let title: String
    var subtitle: String? = nil
    var trailing: AnyView? = nil          // e.g. the ••• menu in Course detail
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 6) {
            ScreenHeader(title: title, showsBack: true, onBack: { dismiss() }) { trailing }
            if let subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppTheme.screenPadding)
            }
        }
        .padding(.bottom, 6)
    }
}

struct CourseSectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.title3.bold())
            .foregroundStyle(AppTheme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Course card

/// One course on the Courses tab: icon, name and progress.
struct CourseCard: View {
    let title: String
    let progress: Double          // 0 ... 1

    private var percent: Int { Int((min(max(progress, 0), 1) * 100).rounded()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: "book")
                    .font(.title3)
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 52, height: 52)
                    .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                Text(title)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
            }

            HStack(spacing: 10) {
                CourseProgressBar(value: progress)
                Text("\(percent)%")
                    .font(.footnote.bold())
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textPrimary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(percent) percent complete")
        .accessibilityAddTraits(.isButton)
    }
}

/// Thin rounded progress bar (indigo on white).
struct CourseProgressBar: View {
    let value: Double             // 0 ... 1
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(AppTheme.surface.opacity(0.85))
                Capsule()
                    .fill(AppTheme.primary)
                    .frame(width: proxy.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Chips

/// Small rounded chip. `style` picks the colors used in the design.
struct CourseInfoChip: View {
    enum Style { case plain, dark, yellow }

    let text: String
    var style: Style = .plain

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(style == .dark ? Color.white : (style == .yellow ? AppTheme.primary : AppTheme.textPrimary))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(background, in: Capsule())
    }

    private var background: Color {
        switch style {
        case .plain:  return AppTheme.surface.opacity(0.85)
        case .dark:   return AppTheme.primary
        case .yellow: return CourseColors.doneFill
        }
    }
}

/// Lays chips out in rows, wrapping to the next line when a row is full.
struct ChipFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, maxWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        CourseCard(title: "Foundation Mathematics", progress: 0.6)
        CourseCard(title: "Database Systems", progress: 0.35)
        ChipFlowLayout {
            CourseInfoChip(text: "New", style: .dark)
            CourseInfoChip(text: "Notes")
            CourseInfoChip(text: "Summary")
            CourseInfoChip(text: "Flashcards")
            CourseInfoChip(text: "Quiz")
            CourseInfoChip(text: "Done", style: .yellow)
        }
    }
    .padding(AppTheme.screenPadding)
    .studyverseBackground()
}

// MARK: - Justified text

/// Reading text with both edges lined up (justified), for notes and summaries.
/// SwiftUI's Text can't justify, so this wraps a UILabel. Long words may be
/// hyphenated a little so lines don't get big gaps between words.
/// Uses the Body text style, so it follows the user's text size setting.
struct JustifiedText: UIViewRepresentable {
    let text: String
    var textStyle: UIFont.TextStyle = .body
    var color: Color = CourseColors.readingText
    var lineSpacing: CGFloat = 6

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .justified
        paragraph.lineSpacing = lineSpacing
        paragraph.hyphenationFactor = 0.3
        label.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont.preferredFont(forTextStyle: textStyle),
            .foregroundColor: UIColor(color),
            .paragraphStyle: paragraph
        ])
    }

    /// Takes the width SwiftUI offers and grows as tall as the text needs.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView label: UILabel, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let fitted = label.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(fitted.height))
    }
}
