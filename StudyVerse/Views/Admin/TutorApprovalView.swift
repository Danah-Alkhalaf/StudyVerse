import Foundation
import Observation
import SwiftUI

// Everything for the Tutor Approval task in one file: the screen and its view model.
// The approve / reject / request info / undo logic is in AdminStore (AdminData.swift).

// MARK: - Tutor Approval screen

// Tutor Approval (Figma frame "06 Admin Tutor Approval").
// The admin opens an application, checks the details and documents,
// then approves it, rejects it or asks for more information.
// Approving gives the person an active tutor account (see approveApplication in AdminStore).
struct TutorApprovalView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var viewModel = TutorApprovalViewModel()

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

                AdminContextTag("Sample data · \(store.pendingTutorCount) pending")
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
                AdminLabeledValue("Experience", value: "\(application.yearsExperience) years teaching")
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
                        documentRow(document)
                    }
                }
                .padding(.top, 8)

                if application.status != .pending {
                    AdminCardActions {
                        AdminActionChip("Move back to pending") {
                            store.reopenApplication(application.id)
                            viewModel.expandedID = nil
                            overlays.toast("Moved back to pending")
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

    // document row from Figma: icon, file name, size and a View button
    private func documentRow(_ document: ApplicationDocument) -> some View {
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
                showDocument(document)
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
        .disabled(selected == nil)
    }

    // MARK: - Pop-ups (tutor approval workflow)

    private func confirmApprove(_ application: TutorApplication) {
        overlays.confirm(
            title: "Approve this application?",
            message: "The applicant will be approved as a tutor.",
            actionTitle: "Approve"
        ) {
            store.approveApplication(application.id)
            viewModel.expandedID = nil
            overlays.toast("Application approved")
        }
    }

    private func confirmReject(_ application: TutorApplication) {
        overlays.confirm(
            title: "Reject this application?",
            message: "The applicant will be notified that the application was rejected.",
            actionTitle: "Reject"
        ) {
            store.rejectApplication(application.id, reason: nil)
            viewModel.expandedID = nil
            overlays.toast("Application rejected")
        }
    }

    private func showRequestInfo(_ application: TutorApplication) {
        overlays.sheet(title: "Request info") {
            AdminComposeSheet(
                placeholder: "e.g. Please upload your teaching certificate.",
                sendTitle: "Send",
                recipient: "\(application.name) · \(application.email)"
            ) { message in
                store.requestMoreInfo(application.id, message: message)
                overlays.toast("Information request sent")
            }
        }
    }

    private func showDocument(_ document: ApplicationDocument) {
        overlays.sheet(title: "Document") {
            AdminInfoSheet {
                HStack(spacing: 10) {
                    AdminIcon(AdminIcons.document)
                        .frame(width: 24, height: 24)
                        .background(AdminTheme.blue, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(document.fileName)
                            .font(AdminFont.subheadlineBold)
                            .foregroundStyle(AdminTheme.text)
                        Text(document.sizeText)
                            .font(AdminFont.footnote)
                            .foregroundStyle(AdminTheme.secondaryText)
                        Text("The file preview appears here once documents are loaded from storage.")
                            .font(AdminFont.footnote)
                            .foregroundStyle(AdminTheme.secondaryText)
                            .padding(.top, 4)
                    }
                }
            }
        }
    }
}

// MARK: - View model

// keeps the screen state: which tab is open (Pending / Approved / Rejected)
// and which application card is open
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
