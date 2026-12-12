import SwiftUI

/// Bottom sheet for reporting a user or a group, then a "Report sent" confirmation. (Task: 29 Nov)
struct ReportSheet: View {
    let kind: ReportKind
    let targetId: String
    let targetName: String
    var chatId: String? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var selectedReason: String?
    @State private var details = ""
    @State private var isSending = false
    @State private var sent = false
    @State private var errorMessage: String?
    @State private var contentHeight: CGFloat = 560

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.svTeal)
                .frame(width: 44, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 20)

            if sent {
                successView
            } else {
                formView
            }
        }
        .foregroundStyle(Color.svPurple)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { newHeight in
            contentHeight = newHeight
        }
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(36)
        .presentationBackground(Color.svSheet)
        .interactiveDismissDisabled(isSending)
        .studyPopup(isPresented: errorBinding,
                    icon: "exclamationmark.triangle",
                    title: "Something went wrong",
                    message: errorMessage ?? "",
                    actionTitle: "OK",
                    cancelTitle: nil)
    }

    // MARK: - Form

    private var formView: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(kind.title)
                .font(.svProfileName)
            Text(kind.subtitle)
                .font(.svDetails)
                .foregroundStyle(Color.svSecondary)
                .padding(.top, 4)

            VStack(spacing: 0) {
                ForEach(kind.reasons, id: \.self) { reason in
                    let isSelected = selectedReason == reason
                    Divider()
                    Button {
                        selectedReason = reason
                    } label: {
                        HStack {
                            Text(reason)
                                .font(Font.svRowSubtitle.weight(isSelected ? .semibold : .regular))
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.svAction)
                            }
                        }
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
                Divider()
            }
            .padding(.top, 16)

            TextField("Add details (optional)", text: $details, axis: .vertical)
                .lineLimit(3...5)
                .font(.svRowSubtitle)
                .padding(12)
                .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 12))
                .padding(.top, 16)

            Button {
                Task { await submit() }
            } label: {
                Group {
                    if isSending {
                        ProgressView().tint(.white)
                    } else {
                        Text("Submit Report")
                    }
                }
                .font(.svButton)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(selectedReason == nil ? Color.svPurple.opacity(0.4) : Color.svPurple, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(selectedReason == nil || isSending)
            .padding(.top, 20)

            Button("Cancel") { dismiss() }
                .font(.svAction)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
                .disabled(isSending)
        }
    }

    // MARK: - Sent

    private var successView: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark")
                .font(.title2.bold())
                .frame(width: 56, height: 56)
                .background(Color.svTeal, in: Circle())
            Text("Report sent")
                .font(.svProfileName)
            Text("Our team will review it. Thanks for helping keep StudyVerse safe.")
                .font(.svDetails)
                .foregroundStyle(Color.svSecondary)
                .multilineTextAlignment(.center)
            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.svButton)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.svPurple, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Sending

    private func submit() async {
        guard let reason = selectedReason else { return }
        isSending = true
        defer { isSending = false }
        do {
            try await ChatService.shared.submitReport(
                kind: kind,
                targetId: targetId,
                targetName: targetName,
                reason: reason,
                details: details.trimmingCharacters(in: .whitespacesAndNewlines),
                chatId: chatId,
                reporterId: CurrentUser.id
            )
            withAnimation { sent = true }
        } catch {
            print("❌ Couldn't send report:", error.localizedDescription)
            errorMessage = "Couldn't send the report. Check your connection and try again."
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }
}
