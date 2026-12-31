import Foundation
import Observation
import SwiftUI

// The approve / reject / request info / undo logic is in AdminStore (AdminData.swift).

// MARK: - Tutor Approval screen

// Approving gives the person an active tutor account (see approveApplication in AdminStore).
struct TutorApprovalView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var viewModel = TutorApprovalViewModel()
    @State private var previewTarget: DocumentPreviewTarget?

    private var selected: TutorApplication? {
        guard let id = viewModel.expandedID else { return nil }
        return store.applications.first { $0.id == id }
    }

    var body: some View {
        let applications = viewModel.applications(from: store.applications)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AdminScreenHeader(title: "Tutor Approval")
                    .padding(.bottom, 1)

                AdminContextTag("\(store.pendingTutorCount) pending")
                    .padding(.bottom, 12)

                AdminSegmented(
                    TutorApplication.Status.allCases,
                    selection: Binding(get: { viewModel.tab }, set: { viewModel.selectTab($0) })
                ) { $0.rawValue }
                    .padding(.bottom, 10)

                if applications.isEmpty {
                    AdminEmptyState(
                        title: "No \(viewModel.tab.rawValue.lowercased()) applications",
                        message: viewModel.tab == .pending ? "You're all caught up." : "Decisions you make will appear here.",
                        systemImage: "person.crop.circle.badge.checkmark"
                    )
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(applications) { application in
                            applicationCard(application)
                        }
                    }
                }
            }
            .adminContentWidth()
        }
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if viewModel.tab == .pending {
                actionBar
            }
        }
        .fullScreenCover(item: $previewTarget) { target in
            DocumentPreviewView(target: target)
        }
    }

    // MARK: - Card

    private func applicationCard(_ application: TutorApplication) -> some View {
        AdminExpandableCard(
            isExpanded: viewModel.expandedID == application.id,
            onToggle: { viewModel.toggle(application.id) },
            avatarName: application.name,
            title: application.name,
            subtitle: application.subjects.joined(separator: " · "),
            chips: chips(for: application),
            trailing: application.appliedAt.adminShortDate
        ) {
            VStack(alignment: .leading, spacing: 0) {
                AdminLabeledValue("Qualification", value: application.qualification)
                if application.yearsExperience > 0 {
                    AdminLabeledValue("Experience", value: "\(application.yearsExperience) years teaching")
                }
                VerificationDetailsSection(uid: application.id)
                AdminLabeledValue("Email", value: application.email)
                AdminLabeledValue("Applied", value: application.appliedAt.adminLongDate)
                if let decidedAt = application.decidedAt {
                    AdminLabeledValue("Decision", value: decidedAt.adminLongDate)
                }
                if let note = application.adminNote, !note.isEmpty {
                    Text("Note: \(note)")
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                        .padding(.top, 4)
                }

                VStack(spacing: 4) {
                    ForEach(application.documents) { document in
                        documentRow(document, uid: application.id)
                    }
                }
                .padding(.top, 8)

                if application.status != .pending {
                    AdminCardActions {
                        AdminActionChip("Move back to pending") {
                            store.reopenApplication(application.id, success: "Moved back to pending")
                            viewModel.expandedID = nil
                        }
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    private func chips(for application: TutorApplication) -> [AdminChipItem] {
        switch application.status {
        case .pending:
            return [AdminChipItem(text: application.infoRequested ? "Info requested" : "Pending", style: .warning)]
        case .approved:
            return [AdminChipItem(text: "Approved", style: .filled)]
        case .rejected:
            return [AdminChipItem(text: "Rejected")]
        }
    }

    private func documentRow(_ document: ApplicationDocument, uid: String) -> some View {
        HStack(spacing: 8) {
            AdminIcon(AdminIcons.document)
                .frame(width: 24, height: 24)
                .background(AdminTheme.blue, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            VStack(alignment: .leading, spacing: 0) {
                Text(document.fileName)
                    .font(AdminFont.subheadlineBold)
                    .foregroundStyle(AdminTheme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(document.sizeText)
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)
            }
            Spacer(minLength: 8)
            Button {
                previewTarget = DocumentPreviewTarget(uid: uid, fileName: document.fileName)
            } label: {
                Text("View")
                    .font(AdminFont.caption)
                    .foregroundStyle(AdminTheme.text)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 1)
                    .background(AdminTheme.blue, in: RoundedRectangle(cornerRadius: AdminTheme.badgeRadius, style: .continuous))
                    .contentShape(Rectangle().inset(by: -10))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View \(document.fileName)")
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 36)
        .background(AdminTheme.white, in: RoundedRectangle(cornerRadius: AdminTheme.smallCardRadius, style: .continuous))
    }

    // MARK: - Bottom bar

    private var actionBar: some View {
        AdminActionBar {
            Button("Reject") {
                if let application = selected { confirmReject(application) }
            }
            .buttonStyle(.admin)
            .frame(maxWidth: 92)

            Button("Request Info") {
                if let application = selected { showRequestInfo(application) }
            }
            .buttonStyle(.admin)
            .frame(maxWidth: 120)

            Button("Approve") {
                if let application = selected { confirmApprove(application) }
            }
            .buttonStyle(.adminProminent)
        }
        // only a pending application can be decided; a decided one uses "Move back to pending"
        .disabled(selected?.status != .pending)
    }

    // MARK: - Pop-ups (tutor approval workflow)

    private func confirmApprove(_ application: TutorApplication) {
        overlays.confirm(
            title: "Approve this application?",
            message: "The applicant will be approved as a tutor.",
            actionTitle: "Approve"
        ) {
            store.approveApplication(application.id, success: "Application approved")
            viewModel.expandedID = nil
        }
    }

    // the reason is required (Reject stays disabled until it's typed); the tutor sees it when logging in
    private func confirmReject(_ application: TutorApplication) {
        overlays.sheet(title: "Reject application") {
            AdminComposeSheet(
                placeholder: "Reason for rejecting, e.g. The certificate could not be verified.",
                sendTitle: "Reject",
                recipient: "\(application.name) · \(application.email)"
            ) { reason in
                store.rejectApplication(application.id, reason: reason, success: "Application rejected")
                viewModel.expandedID = nil
            }
        }
    }

    private func showRequestInfo(_ application: TutorApplication) {
        overlays.sheet(title: "Request info") {
            AdminComposeSheet(
                placeholder: "e.g. Please upload your teaching certificate.",
                sendTitle: "Send",
                recipient: "\(application.name) · \(application.email)"
            ) { message in
                store.requestMoreInfo(application.id, message: message, success: "Information request sent")
            }
        }
    }
}

// MARK: - View model

@MainActor
@Observable
final class TutorApprovalViewModel {
    var tab: TutorApplication.Status = .pending
    var expandedID: TutorApplication.ID?
    var toast: String?

    var isConfirmingReject = false
    var isRequestingInfo = false
    var previewDocument: ApplicationDocument?

    func applications(from all: [TutorApplication]) -> [TutorApplication] {
        all
            .filter { $0.status == tab }
            .sorted { $0.appliedAt > $1.appliedAt }
    }

    func count(_ status: TutorApplication.Status, in all: [TutorApplication]) -> Int {
        all.filter { $0.status == status }.count
    }

    func toggle(_ id: TutorApplication.ID) {
        expandedID = expandedID == id ? nil : id
    }

    func selectTab(_ newTab: TutorApplication.Status) {
        tab = newTab
        expandedID = nil
    }
}
