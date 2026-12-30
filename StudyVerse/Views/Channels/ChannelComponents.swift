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
                        .background(AppTheme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                ShareLink(item: "Join my StudyVerse channel with the code \(code)") {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primary)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                        .background(AppTheme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }
}

// MARK: - Back bar (back button only, used above the centered channel hero)

struct ChannelBackBar<Trailing: View>: View {
    let trailing: () -> Trailing
    @Environment(\.dismiss) private var dismiss

    init(@ViewBuilder trailing: @escaping () -> Trailing) {
        self.trailing = trailing
    }

    var body: some View {
        HStack {
            HeaderCircleButton(systemImage: "chevron.left", label: "Back") { dismiss() }
            Spacer()
            trailing()
        }
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 25)
        .padding(.bottom, 8)
    }
}

extension ChannelBackBar where Trailing == EmptyView {
    init() { self.init { EmptyView() } }
}

// MARK: - Hero (initials circle, name, "Course · 48 students")

struct ChannelHero: View {
    let channel: ChannelModel
    let studentCount: Int

    var body: some View {
        VStack(spacing: 6) {
            ChannelInitialsCircle(text: channel.initials, size: 64)
            Text(channel.name)
                .font(.title2.bold())
                .foregroundStyle(AppTheme.textPrimary)
                .multilineTextAlignment(.center)
            Text("\(channel.courseName) · \(studentCount) student\(studentCount == 1 ? "" : "s")")
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

struct ChannelInitialsCircle: View {
    let text: String
    var size: CGFloat = 44

    var body: some View {
        Text(text)
            .font(.system(size: size * 0.34, weight: .bold))
            .foregroundStyle(AppTheme.primary)
            .frame(width: size, height: size)
            .background(AppTheme.avatarFill, in: Circle())
            .accessibilityHidden(true)
    }
}

extension ChannelModel {
    /// "Section A" -> "SA"
    var initials: String {
        let letters = name.split(separator: " ")
            .compactMap { $0.first(where: { $0.isLetter || $0.isNumber }) }
            .prefix(2)
        let result = String(letters).uppercased()
        return result.isEmpty ? "CH" : result
    }
}

// MARK: - Segmented tabs (Overview | Materials | Members)

struct ChannelTabBar: View {
    let tabs: [String]
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(tabs.indices, id: \.self) { index in
                let isSelected = selection == index
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { selection = index }
                } label: {
                    Text(tabs[index])
                        .font(.footnote.weight(isSelected ? .bold : .semibold))
                        .foregroundStyle(isSelected ? AppTheme.primary : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background {
                            if isSelected {
                                Capsule().fill(AppTheme.surface)
                                    .overlay(Capsule().strokeBorder(AppTheme.primary.opacity(0.25), lineWidth: 1))
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(AppTheme.card.opacity(0.7), in: Capsule())
    }
}

// MARK: - Search field

struct ChannelSearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.footnote)
                .foregroundStyle(AppTheme.textSecondary)
                .accessibilityHidden(true)
            TextField(placeholder, text: $text)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 12)
        .frame(minHeight: AppTheme.minTapSize)
        .background(AppTheme.surface.opacity(0.85), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - Stat tile and chip

struct ChannelStatTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(AppTheme.textPrimary)
            Text(label)
                .font(.caption2)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct ChannelChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AppTheme.primary)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(AppTheme.surface.opacity(0.75), in: Capsule())
    }
}

// MARK: - Rows

// MARK: - Course heading above a group of channels

/// "📚  Data Structures / IT8108 · 2 channels": a small card-like heading,
/// so a course stands out from the channel cards under it.
struct CourseSectionHeader: View {
    let name: String
    var code: String = ""
    let channelCount: Int

    private var details: String {
        let count = "\(channelCount) channel\(channelCount == 1 ? "" : "s")"
        let cleanCode = code.trimmingCharacters(in: .whitespaces)
        // Skip the code when it's the same as the name (e.g. a course called "IT 6023").
        let sameAsName = cleanCode.replacingOccurrences(of: " ", with: "").lowercased()
            == name.replacingOccurrences(of: " ", with: "").lowercased()
        return cleanCode.isEmpty || sameAsName ? count : "\(cleanCode.uppercased()) · \(count)"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "books.vertical.fill")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(name.isEmpty ? "Course" : name)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(2)
                Text(details)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Channel card: initials circle, name, "Course · 48 students", chevron and chips.
/// Under a course heading pass showsCourse: false, so the course name isn't repeated.
struct ChannelRow: View {
    let channel: ChannelModel
    var showsTutor = false
    var showsCourse = true

    private var subtitle: String {
        let students = "\(channel.memberCount) student\(channel.memberCount == 1 ? "" : "s")"
        return showsCourse ? "\(channel.courseName) · \(students)" : students
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ChannelInitialsCircle(text: channel.initials, size: 44)

                VStack(alignment: .leading, spacing: 2) {
                    Text(channel.name)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                    .accessibilityHidden(true)
            }

            HStack(spacing: 6) {
                if channel.isArchived {
                    ChannelChip(text: "Archived")
                } else {
                    ChannelChip(text: "Code \(channel.joinCode)")
                }
                if showsTutor { ChannelChip(text: channel.tutorName) }
            }
        }
        .padding(14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Material card: file icon, title, "Uploaded Oct 12 · 1.2 MB", and chips for
/// what students get (PDF · Summary · Notes · Cards · Quiz).
struct MaterialRow: View {
    let material: MaterialModel
    var onOpen: () -> Void
    var onDelete: (() -> Void)? = nil     // only the tutor passes this

    private var subtitle: String {
        var parts: [String] = []
        if let date = material.createdAt {
            parts.append("Uploaded " + date.formatted(.dateTime.month(.abbreviated).day()))
        }
        parts.append(material.sizeText)
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onOpen) {
                HStack(spacing: 12) {
                    Image(systemName: material.kind.icon)
                        .font(.title3)
                        .foregroundStyle(AppTheme.primary)
                        .frame(width: 40, height: 40)
                        .background(AppTheme.surface.opacity(0.75), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(material.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .multilineTextAlignment(.leading)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textSecondary)
                        HStack(spacing: 6) {
                            if material.sharedChips.isEmpty {
                                ChannelChip(text: onDelete == nil ? material.kind.label : "Not assigned")
                            } else {
                                ForEach(material.sharedChips, id: \.self) { ChannelChip(text: $0) }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    if onDelete == nil {
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .accessibilityHidden(true)
                    }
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
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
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


/// Displays text extracted from a PDF. No original document URL is required.
struct ExtractedPDFMaterialView: View {
    let material: MaterialModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(material.title)
                        .font(.title2.bold())
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(material.extractedText ?? "This is an older material record. Its extracted text is not available.")
                        .font(.body)
                        .foregroundStyle(AppTheme.textPrimary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(AppTheme.screenPadding)
            }
            .background(AppTheme.backgroundBase)
            .navigationTitle("Extracted PDF Text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
