//
//  CourseComponents.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Small pieces used by the Courses screens: the pill switch
//  (Courses | Group Quiz, Join code | Browse), the course card,
//  its progress bar and its info chips.
//

import SwiftUI

// MARK: - Pill switch

/// Two or more options in a rounded pill. The selected one gets a white pill
/// that slides between options.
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
                        .font(.subheadline.weight(isOn ? .bold : .semibold))
                        .foregroundStyle(isOn ? AppTheme.textPrimary : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                        .background {
                            if isOn {
                                Capsule()
                                    .fill(Color.white.opacity(0.9))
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

// MARK: - Course card

/// One course on the Courses tab: name, progress, next quiz and channel count.
struct CourseCard: View {
    let title: String
    let progress: Double          // 0 ... 1
    let quizText: String          // "Quiz Sun · 6:00 PM" or "No quiz scheduled"
    let channelCount: Int

    private var percent: Int { Int((min(max(progress, 0), 1) * 100).rounded()) }
    private var channelText: String { "\(channelCount) channel\(channelCount == 1 ? "" : "s")" }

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

            HStack(spacing: 8) {
                CourseInfoChip(text: quizText)
                CourseInfoChip(text: channelText)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(percent) percent complete, \(quizText), \(channelText)")
        .accessibilityAddTraits(.isButton)
    }
}

/// Thin rounded progress bar (indigo on white).
struct CourseProgressBar: View {
    let value: Double             // 0 ... 1

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.85))
                Capsule()
                    .fill(AppTheme.primary)
                    .frame(width: proxy.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

/// Small white chip on a course card.
struct CourseInfoChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppTheme.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.85), in: Capsule())
    }
}

#Preview {
    VStack(spacing: 16) {
        CourseCard(title: "Foundation Mathematics", progress: 0.6, quizText: "Quiz Sun · 6:00 PM", channelCount: 3)
        CourseCard(title: "Database Systems", progress: 0.35, quizText: "No quiz scheduled", channelCount: 1)
    }
    .padding(AppTheme.screenPadding)
    .studyverseBackground()
}
