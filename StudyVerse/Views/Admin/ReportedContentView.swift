import Observation
import SwiftUI
import FirebaseFirestore

// Reported content (Figma frame "04 Admin Reported Content") and moderation.
//
// Reads reports/{id} documents that have a "type" field (written by Malak's
// ChatService.submitReport from ReportSheet): type ("user" | "group"), reportedId,
// reportedName, reporterId, reason, details, chatId (group reports), status, createdAt.
// A report has no message id or message text, so for group reports "View content"
// loads the latest messages of the chat and the admin picks the one to delete.
//
// Tabs: All / New / In Review / Closed (status "open" / "inReview" / "closed").
// Bottom bar for the open card: Dismiss (or Resolve after an action) / Escalate / Investigate.
// Card actions: Warn user / View content / Deactivate user.
// The Firestore writes are in AdminService+Reports.swift.

// MARK: - Model

struct ReportedItem: Identifiable, Hashable {
    enum Kind: String, Hashable {
        case user
        case group
    }

    let id: String
    var kind: Kind
    var reporterId: String
    var reporterName: String
    var reportedId: String
    var reportedName: String
    var reportedRole: ManagedUser.Role?
    var chatId: String?
    var messageId: String?
    var messageText: String?
    var reason: String
    var details: String
    var createdAt: Date
    var status: ContentReport.Status
    var severity: AdminPriority
    var resolution: String?
    var adminNote: String?
    var resolvedBy: String?
    var resolvedAt: Date?
    var actionsTaken: [String]

    /// The user Warn / Deactivate apply to (only user reports name one).
    var reportedUserId: String? { kind == .user && !reportedId.isEmpty ? reportedId : nil }

    var title: String { kind == .group ? "Group report" : "User report" }
    var isClosed: Bool { status == .closed }
    var isEscalated: Bool { severity == .high && status != .new }

    /// Text shown in the quote box.
    var quote: String { messageText ?? (details.isEmpty ? reason : details) }

    /// Status chip text: "New", "In Review", "Dismissed", "Actioned".
    var statusText: String {
        guard isClosed else { return status.rawValue }
        switch resolution {
        case "dismissed": return "Dismissed"
        case "actioned": return "Actioned"
        default: return status.rawValue
        }
    }

    init(doc: AdminReportDoc, users: [String: AdminUserDoc]) {
        let data = doc.data
        id = doc.id
        kind = (data["type"] as? String) == "group" ? .group : .user
        reporterId = data["reporterId"] as? String ?? ""
        reporterName = users[reporterId]?.displayName ?? "Unknown user"
        reportedId = data["reportedId"] as? String ?? ""
        let storedName = data["reportedName"] as? String ?? "Unknown"
        if kind == .user, let user = users[reportedId] {
            reportedName = user.displayName
            reportedRole = ManagedUser.Role(user.role)
        } else {
            reportedName = storedName
            reportedRole = nil
        }
        chatId = (data["chatId"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        messageId = (data["messageId"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        messageText = (data["messageText"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        reason = data["reason"] as? String ?? "Other"
        details = (data["details"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        createdAt = doc.createdAt ?? Date()
        adminNote = data["adminNote"] as? String
        resolvedBy = data["resolvedByName"] as? String
        resolvedAt = (data["resolvedAt"] as? Timestamp)?.dateValue()
        actionsTaken = data["actionsTaken"] as? [String] ?? []
        resolution = (data["resolution"] as? String)?.lowercased()

        // same mapping as AdminService.contentStatus / priority, so Home and the navbar badge agree
        switch (data["status"] as? String ?? "open").lowercased() {
        case "inreview", "in_review", "in review": status = .inReview
        case "closed", "resolved": status = .closed
        default: status = .new
        }
        let severityText = (data["severity"] as? String ?? "").capitalized
        severity = AdminPriority(rawValue: severityText) ?? .medium
    }
}

// MARK: - View model

@MainActor
@Observable
final class ReportedContentViewModel {
    enum Tab: String, CaseIterable, Hashable {
        case all = "All"
        case new = "New"
        case inReview = "In Review"
        case closed = "Closed"

        var status: ContentReport.Status? {
            switch self {
            case .all: nil
            case .new: .new
            case .inReview: .inReview
            case .closed: .closed
            }
        }
    }

    var tab: Tab = .all
    var searchText = ""
    var severityFilter: AdminPriority?
    var expandedID: String?
    var isBusy = false
    var errorMessage: String?

    private(set) var items: [ReportedItem] = []
    /// uid -> display name (names the sender of a message in View content)
    private(set) var names: [String: String] = [:]
    private(set) var hasLoaded = false

    @ObservationIgnored private var reportDocs: [AdminReportDoc] = []
    @ObservationIgnored private var userDocs: [String: AdminUserDoc] = [:]
    @ObservationIgnored private var listeners: [ListenerRegistration] = []

    func startListening() {
        guard listeners.isEmpty else { return }
        let service = AdminService.shared
        let onError: (Error) -> Void = { [weak self] _ in
            self?.errorMessage = "Couldn't load reports. Check your connection and admin access."
        }
        listeners.append(service.listenToReports(onChange: { [weak self] docs in
            self?.reportDocs = docs.filter { $0.isContentReport }
            self?.hasLoaded = true
            self?.rebuild()
        }, onError: onError))
        listeners.append(service.listenToUsers(onChange: { [weak self] docs in
            self?.userDocs = Dictionary(docs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            self?.rebuild()
        }, onError: onError))
    }

    func stopListening() {
        listeners.forEach { $0.remove() }
        listeners.removeAll()
    }

    private func rebuild() {
        items = reportDocs.map { ReportedItem(doc: $0, users: userDocs) }
        names = userDocs.mapValues { $0.displayName }
    }

    var unresolvedCount: Int { items.filter { !$0.isClosed }.count }

    var selected: ReportedItem? {
        guard let expandedID else { return nil }
        return items.first { $0.id == expandedID }
    }

    func visibleItems() -> [ReportedItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return items
            .filter { item in
                let tabMatches = tab.status.map { item.status == $0 } ?? true
                let severityMatches = severityFilter.map { item.severity == $0 } ?? true
                let searchMatches = query.isEmpty
                    || item.reporterName.localizedCaseInsensitiveContains(query)
                    || item.reportedName.localizedCaseInsensitiveContains(query)
                    || item.reason.localizedCaseInsensitiveContains(query)
                    || item.details.localizedCaseInsensitiveContains(query)
                    || (item.messageText?.localizedCaseInsensitiveContains(query) ?? false)
                return tabMatches && severityMatches && searchMatches
            }
            .sorted { lhs, rhs in
                // unresolved first, newest first
                if lhs.isClosed != rhs.isClosed { return !lhs.isClosed }
                return lhs.createdAt > rhs.createdAt
            }
    }

    func toggle(_ id: String) {
        expandedID = expandedID == id ? nil : id
    }

    /// Runs one Firestore write; the listener brings the change back to the list.
    func run(_ success: String, overlays: AdminOverlayCenter, work: @escaping @MainActor () async throws -> Void) {
        guard !isBusy else { return }
        isBusy = true
        Task {
            do {
                try await work()
                overlays.toast(success)
            } catch {
                overlays.toast((error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again.")
            }
            isBusy = false
        }
    }
}

// MARK: - Screen

struct ReportedContentView: View {
    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var viewModel = ReportedContentViewModel()

    var body: some View {
        let visible = viewModel.visibleItems()

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AdminScreenHeader(title: "Reported Content")
                    .padding(.bottom, 1)

                AdminContextTag("Live data · \(viewModel.unresolvedCount.formatted()) unresolved")
                    .padding(.bottom, 12)

                AdminSegmented(ReportedContentViewModel.Tab.allCases, selection: $viewModel.tab) { $0.rawValue }
                    .padding(.bottom, 10)

                AdminSearchField(text: $viewModel.searchText, prompt: "Search reporter, user or reason") {
                    severityMenu
                }
                .padding(.bottom, 12)

                if !viewModel.hasLoaded {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                } else if visible.isEmpty {
                    AdminEmptyState(title: "No reports", message: "Nothing matches this filter.", systemImage: "checkmark.shield")
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(visible) { item in
                            card(item)
                        }
                    }
                }
            }
            .adminContentWidth()
        }
        .scrollDismissesKeyboard(.interactively)
        .adminBackground()
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
        .onAppear { viewModel.startListening() }
        .onDisappear { viewModel.stopListening() }
        .onChange(of: viewModel.errorMessage) { _, message in
            guard let message else { return }
            overlays.toast(message)
            viewModel.errorMessage = nil
        }
    }

    private var severityMenu: some View {
        Menu {
            Picker("Severity", selection: $viewModel.severityFilter) {
                Text("All severities").tag(AdminPriority?.none)
                ForEach(AdminPriority.allCases) { severity in
                    Text(severity.rawValue).tag(AdminPriority?.some(severity))
                }
            }
        } label: {
            AdminFiltersLabel(isActive: viewModel.severityFilter != nil)
        }
        .accessibilityLabel("Filter by severity")
    }

    // MARK: - Card

    private func card(_ item: ReportedItem) -> some View {
        let isExpanded = viewModel.expandedID == item.id
        return AdminExpandableCard(
            isExpanded: isExpanded,
            onToggle: { viewModel.toggle(item.id) },
            avatarName: item.reportedName,
            title: item.title,
            subtitle: "Reported by \(item.reporterName) · \(item.createdAt.adminAgo)",
            chips: chips(for: item),
            trailing: isExpanded ? nil : item.createdAt.adminRelative
        ) {
            VStack(alignment: .leading, spacing: 0) {
                Text("“\(item.quote)”")
                    .font(AdminFont.subheadline)
                    .foregroundStyle(AdminTheme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AdminTheme.white, in: RoundedRectangle(cornerRadius: AdminTheme.smallCardRadius, style: .continuous))
                    .padding(.top, 3)
                    .padding(.bottom, 6)
                AdminLabeledValue(item.kind == .group ? "Reported group" : "Reported user",
                                  value: item.reportedRole.map { "\(item.reportedName) · \($0.rawValue)" } ?? item.reportedName)
                AdminLabeledValue("Reason", value: item.reason)
                if !item.actionsTaken.isEmpty {
                    AdminLabeledValue("Actions taken", value: item.actionsTaken.joined(separator: ", "))
                }
                if let resolver = item.resolvedBy, item.isClosed {
                    AdminLabeledValue("Closed by", value: item.resolvedAt.map { "\(resolver) · \($0.adminShortDate)" } ?? resolver)
                }
                if let note = item.adminNote, !note.isEmpty {
                    Label(note, systemImage: "note.text")
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                        .padding(.top, 2)
                }
                AdminCardActions {
                    AdminActionChip("Warn user") { confirmWarn(item) }
                        .disabled(viewModel.isBusy || item.reportedUserId == nil
                                  || item.actionsTaken.contains(ReportAction.warned))
                    AdminActionChip("View content") { showContent(item) }
                    AdminActionChip("Deactivate user") { confirmDeactivate(item) }
                        .disabled(viewModel.isBusy || item.reportedUserId == nil
                                  || item.actionsTaken.contains(ReportAction.deactivated))
                }
                .padding(.top, 2)
            }
        }
    }

    private func chips(for item: ReportedItem) -> [AdminChipItem] {
        var chips = [
            AdminChipItem(text: item.severity.rawValue, style: item.severity == .high ? .filled : .soft),
            AdminChipItem(text: item.statusText, style: item.status == .inReview ? .warning : .soft),
        ]
        if item.isEscalated, !item.isClosed {
            chips.append(AdminChipItem(text: "Escalated", style: .filled))
        }
        return chips
    }

    // MARK: - Bottom bar (Figma Action Bar "Preset=Reports"), for the open card

    private var actionBar: some View {
        let selected = viewModel.selected
        let hasActions = !(selected?.actionsTaken.isEmpty ?? true)

        return AdminActionBar {
            Button(hasActions ? "Resolve" : "Dismiss") {
                if let selected { confirmClose(selected) }
            }
            .buttonStyle(.admin)
            .frame(maxWidth: 96)
            .disabled(selected == nil || selected?.isClosed == true || viewModel.isBusy)

            Button("Escalate") {
                if let selected { confirmEscalate(selected) }
            }
            .buttonStyle(.admin)
            .frame(maxWidth: 104)
            .disabled(selected == nil || selected?.isEscalated == true || viewModel.isBusy)

            Button(selected?.isClosed == true ? "Reopen" : "Investigate") {
                guard let selected else { return }
                let wasClosed = selected.isClosed
                viewModel.run(wasClosed ? "Report reopened" : "Marked as under investigation", overlays: overlays) {
                    try await AdminService.shared.markReportInReview(id: selected.id, escalate: false)
                }
            }
            .buttonStyle(.adminProminent)
            .disabled(selected == nil || selected?.status == .inReview || viewModel.isBusy)
        }
    }

    // MARK: - Pop-ups

    private func confirmClose(_ item: ReportedItem) {
        let actioned = !item.actionsTaken.isEmpty
        overlays.confirm(
            title: actioned ? "Resolve this report?" : "Dismiss this report?",
            message: actioned
                ? "The report will be closed with the actions you took."
                : "The report will be closed with no action taken.",
            actionTitle: actioned ? "Resolve" : "Dismiss"
        ) {
            viewModel.run(actioned ? "Report resolved" : "Report dismissed", overlays: overlays) {
                try await AdminService.shared.resolveReport(id: item.id,
                                                            resolution: actioned ? "actioned" : "dismissed",
                                                            note: "", actionsTaken: item.actionsTaken)
            }
            viewModel.expandedID = nil
        }
    }

    private func confirmEscalate(_ item: ReportedItem) {
        overlays.confirm(
            title: "Escalate this report?",
            message: "It will be marked High severity and moved to In Review.",
            actionTitle: "Escalate"
        ) {
            viewModel.run("Report escalated", overlays: overlays) {
                try await AdminService.shared.markReportInReview(id: item.id, escalate: true)
            }
        }
    }

    private func confirmWarn(_ item: ReportedItem) {
        guard let uid = item.reportedUserId else { return }
        overlays.confirm(
            title: "Warn \(item.reportedName)?",
            message: "Adds a warning to the user's account and records it on this report.",
            actionTitle: "Warn user"
        ) {
            viewModel.run("Warning recorded", overlays: overlays) {
                try await AdminService.shared.warnUser(uid: uid)
                try await AdminService.shared.addReportAction(id: item.id, action: ReportAction.warned,
                                                              markInReview: item.status == .new)
            }
        }
    }

    private func confirmDeactivate(_ item: ReportedItem) {
        guard let uid = item.reportedUserId else { return }
        overlays.confirm(
            title: "Deactivate \(item.reportedName)?",
            message: "The account is suspended and can't log in until an admin reactivates it in User Management.",
            actionTitle: "Deactivate"
        ) {
            viewModel.run("User deactivated", overlays: overlays) {
                try await AdminService.shared.suspendUser(uid: uid)
                try await AdminService.shared.addReportAction(id: item.id, action: ReportAction.deactivated,
                                                              markInReview: item.status == .new)
            }
        }
    }

    private func showContent(_ item: ReportedItem) {
        overlays.sheet(title: "Reported content") {
            ReportContentSheet(item: item, names: viewModel.names)
        }
    }
}

// labels saved in reports/{id}.actionsTaken
enum ReportAction {
    static let warned = "Warned user"
    static let deactivated = "Deactivated user"
    static let deletedMessage = "Deleted message"
}

// MARK: - View content sheet

private struct ReportContentSheet: View {
    let item: ReportedItem
    let names: [String: String]

    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var messages: [AdminChatMessage] = []
    @State private var isLoadingMessages = false
    @State private var messagesFailed = false
    @State private var selectedMessageID: String?
    @State private var isBusy = false
    @State private var isConfirmingDelete = false

    private var selectedMessage: AdminChatMessage? {
        guard let selectedMessageID else { return nil }
        return messages.first { $0.id == selectedMessageID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    AdminLabeledValue("Status", value: item.statusText)
                    AdminLabeledValue("Severity", value: item.severity.rawValue)
                    AdminLabeledValue("Reason", value: item.reason)
                    AdminLabeledValue(item.kind == .group ? "Group" : "User", value: item.reportedName)
                    AdminLabeledValue("Reporter", value: item.reporterName)
                    AdminLabeledValue("Date", value: item.createdAt.formatted(.dateTime.month(.abbreviated).day().year().hour().minute()))
                    Text("“\(item.quote)”")
                        .font(AdminFont.subheadline)
                        .foregroundStyle(AdminTheme.text)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AdminTheme.aqua, in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))

                if item.chatId != nil {
                    messagesSection
                } else {
                    Text("User reports don't include a message. Use Warn or Deactivate on the card if needed.")
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                }

                HStack(spacing: 8) {
                    Button("Close") { overlays.dismiss() }
                        .buttonStyle(.admin)
                    if item.chatId != nil {
                        Button("Delete message") { isConfirmingDelete = true }
                            .buttonStyle(.adminProminent)
                            .disabled(isBusy || (selectedMessage == nil && item.messageId == nil))
                    }
                }
            }
        }
        .frame(maxHeight: 520)
        .task { await loadMessages() }
        .confirmationDialog(
            "Delete this message?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete message", role: .destructive) { deleteSelected() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The message is removed for everyone in the chat. This can't be undone.")
        }
    }

    private var messagesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Recent messages (tap one to select it)")
                .font(AdminFont.footnoteSemibold)
                .foregroundStyle(AdminTheme.text)
            if isLoadingMessages {
                ProgressView().frame(maxWidth: .infinity)
            } else if messagesFailed {
                Text("Couldn't load the messages. The chat may have been deleted.")
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)
            } else if messages.isEmpty {
                Text("No messages in this chat.")
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)
            } else {
                VStack(spacing: 6) {
                    ForEach(messages) { message in
                        messageRow(message)
                    }
                }
            }
        }
    }

    private func messageRow(_ message: AdminChatMessage) -> some View {
        let isSelected = selectedMessageID == message.id
        let sender = names[message.senderId] ?? "Unknown user"
        let content = message.text.isEmpty ? (message.hasAttachment ? "[attachment]" : "[empty]") : message.text
        let sentText = message.sentAt.map { $0.adminRelative } ?? ""
        let header = sentText.isEmpty ? sender : sender + " · " + sentText
        return Button {
            selectedMessageID = isSelected ? nil : message.id
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(header)
                    .font(AdminFont.footnote)
                    .foregroundStyle(AdminTheme.secondaryText)
                Text(content)
                    .font(AdminFont.subheadline)
                    .foregroundStyle(AdminTheme.text)
                    .multilineTextAlignment(.leading)
                    .lineLimit(4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(isSelected ? AdminTheme.blue : AdminTheme.white,
                        in: RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: AdminTheme.cornerRadius, style: .continuous)
                        .strokeBorder(AdminTheme.indigo, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func loadMessages() async {
        guard let chatId = item.chatId else { return }
        isLoadingMessages = true
        messagesFailed = false
        do {
            messages = try await AdminService.shared.recentMessages(chatId: chatId)
            if let id = item.messageId, messages.contains(where: { $0.id == id }) {
                selectedMessageID = id
            }
        } catch {
            messagesFailed = true
        }
        isLoadingMessages = false
    }

    private func deleteSelected() {
        guard let chatId = item.chatId, let messageId = selectedMessage?.id ?? item.messageId else { return }
        isBusy = true
        Task {
            do {
                try await AdminService.shared.deleteMessage(chatId: chatId, messageId: messageId)
                try await AdminService.shared.addReportAction(id: item.id, action: ReportAction.deletedMessage,
                                                              markInReview: item.status == .new)
                messages.removeAll { $0.id == messageId }
                selectedMessageID = nil
                overlays.toast("Message deleted")
            } catch {
                overlays.toast((error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again.")
            }
            isBusy = false
        }
    }
}
