//
//  ChannelComponents.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Small pieces shared by the channel screens: join-code card, rows,
//  a plain header with a back button, and an in-app browser for materials.
//

import SwiftUI
import SafariServices

// MARK: - Header with a back button (works with the hidden navigation bar)

struct ChannelHeader<Trailing: View>: View {
    let title: String
    let trailing: () -> Trailing
    @Environment(\.dismiss) private var dismiss

    init(title: String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        ScreenHeader(title: title, showsBack: true, onBack: { dismiss() }, trailing: trailing)
    }
}

extension ChannelHeader where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}

// MARK: - Join code card

struct JoinCodeCard: View {
    let code: String
    @State private var copied = false

    var body: some View {
        VStack(spacing: 10) {
            Text("Join code")
                .font(.footnote.bold())
                .foregroundStyle(AppTheme.textSecondary)

            Text(code)
                .font(.system(size: 38, weight: .bold, design: .monospaced))
                .tracking(6)
                .foregroundStyle(AppTheme.textPrimary)
                .accessibilityLabel("Join code \(code.map(String.init).joined(separator: " "))")

            HStack(spacing: 12) {
                Button {
                    UIPasteboard.general.string = code
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primary)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                        .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                ShareLink(item: "Join my StudyVerse channel with the code \(code)") {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primary)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                        .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }
}

// MARK: - Rows

struct ChannelRow: View {
    let channel: ChannelModel
    var showsTutor = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "bubble.left.and.text.bubble.right.fill")
                .font(.title3)
                .foregroundStyle(AppTheme.primary)
                .frame(width: 44, height: 44)
                .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(channel.name)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(showsTutor ? "Tutor: \(channel.tutorName)"
                                : "\(channel.memberCount) student\(channel.memberCount == 1 ? "" : "s")")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct MaterialRow: View {
    let material: MaterialModel
    var onOpen: () -> Void
    var onDelete: (() -> Void)? = nil     // only the tutor passes this

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    Image(systemName: material.kind.icon)
                        .font(.title3)
                        .foregroundStyle(AppTheme.primary)
                        .frame(width: 44, height: 44)
                        .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(material.title)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                            .multilineTextAlignment(.leading)
                        Text("\(material.kind.label) · \(material.sizeText)")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the file")

            if let onDelete {
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .foregroundStyle(AppTheme.error)
                        .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                }
                .accessibilityLabel("Delete \(material.title)")
            }
        }
        .padding(14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.title3.bold())
            .foregroundStyle(AppTheme.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - In-app browser for opening materials

struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

struct SafariItem: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}
