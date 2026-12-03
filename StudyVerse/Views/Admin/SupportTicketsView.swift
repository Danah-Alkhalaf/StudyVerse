import Foundation
import Observation
import SwiftUI

// Everything for the Support Tickets task in one file: the screen, the assign sheet and the view model.
// The status / reply / assign / note logic is in AdminStore (AdminData.swift).

// MARK: - Support screen

// Support tickets (Figma frame "03 Admin Support").
// The admin can filter and search tickets, open a ticket, reply, assign it,
// add a note, and change its status (Set Pending, Resolve, Reopen).
struct SupportTicketsView: View {
    @Environment(AdminStore.self) private var store
    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var viewModel = SupportTicketsViewModel()

    private var selected: SupportTicket? {
        guard let id = viewModel.expandedID else { return nil }
        return store.tickets.first { $0.id == id }
    }

    var body: some View {
        let tickets = viewModel.tickets(from: store.tickets)
        let totalTickets = AdminSampleTotals.adjusted(
            AdminSampleTotals.tickets,
            initialRecords: AdminSampleTotals.initialTickets,
            currentRecords: store.tickets.count
        )

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AdminScreenHeader(title: "Support")
                    .padding(.bottom, 1)

                AdminContextTag("Sample data · \(totalTickets.formatted()) tickets")
                    .padding(.bottom, 12)

                AdminSegmented(SupportTicketsViewModel.Tab.allCases, selection: $viewModel.tab) { $0.rawValue }
                    .padding(.bottom, 10)

                AdminSearchField(text: $viewModel.searchText, prompt: "Search ticket ID or user") {
                    priorityMenu
                }
                .padding(.bottom, 12)

                if tickets.isEmpty {
                    AdminEmptyState(title: "No tickets", message: "Nothing matches this filter.", systemImage: "tray")
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(tickets) { ticket in
                            ticketCard(ticket)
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
    }

    private var priorityMenu: some View {
        Menu {
            Picker("Priority", selection: $viewModel.priorityFilter) {
                Text("All priorities").tag(AdminPriority?.none)
                ForEach(AdminPriority.allCases) { priority in
                    Text(priority.rawValue).tag(AdminPriority?.some(priority))
                }
            }
        } label: {
            AdminFiltersLabel(isActive: viewModel.priorityFilter != nil)
        }
        .accessibilityLabel("Filter by priority")
    }

    // MARK: - Card

    private func ticketCard(_ ticket: SupportTicket) -> some View {
        AdminExpandableCard(
            isExpanded: viewModel.expandedID == ticket.id,
            onToggle: { viewModel.toggle(ticket.id) },
            avatarName: ticket.requesterName,
            title: ticket.title,
            subtitle: "\(ticket.code) · \(ticket.requesterName) · \(ticket.requesterRole.rawValue)",
            chips: [
                AdminChipItem(text: ticket.priority.rawValue, style: ticket.priority == .high ? .filled : .soft),
                AdminChipItem(text: ticket.status.rawValue, style: ticket.status == .pending ? .warning : .soft),
            ],
            trailing: ticket.submittedAt.adminShortDate
        ) {
            VStack(alignment: .leading, spacing: 0) {
                Text("“\(ticket.message)”")
                    .font(AdminFont.subheadline)
                    .foregroundStyle(AdminTheme.text)
                    .padding(.bottom, 2)
                AdminLabeledValue("Category", value: ticket.category)
                AdminLabeledValue("Submitted", value: ticket.submittedAt.formatted(.dateTime.month(.abbreviated).day().hour().minute()))
                if let assignee = ticket.assignee {
                    AdminLabeledValue("Assigned to", value: assignee)
                }
                if let lastReply = ticket.replies.last {
                    Text("Last reply: \(lastReply)")
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                        .padding(.top, 4)
                }
                ForEach(Array(ticket.notes.enumerated()), id: \.offset) { _, note in
                    Label(note, systemImage: "note.text")
                        .font(AdminFont.footnote)
                        .foregroundStyle(AdminTheme.secondaryText)
                        .padding(.top, 2)
                }
                AdminCardActions {
                    AdminActionChip("Reply") { showReply(for: ticket) }
                    AdminActionChip("Assign") { showAssign(for: ticket) }
                    AdminActionChip("Add note") { showAddNote(for: ticket) }
                }
                .padding(.top, 4)
            }
        }
    }

    // MARK: - Bottom bar (ticket status management)

    private var actionBar: some View {
        AdminActionBar {
            Button("Set Pending") {
                guard let ticket = selected else { return }
                store.setTicketStatus(.pending, ticket: ticket.id)
                overlays.toast("Ticket set to pending")
            }
            .buttonStyle(AdminButtonStyle(font: AdminFont.subheadlineBold))
            .frame(maxWidth: 106)
            .disabled(selected == nil || selected?.status == .pending)

            Button(selected?.status == .resolved ? "Reopen" : "Resolve") {
                guard let ticket = selected else { return }
                if ticket.status == .resolved {
                    store.setTicketStatus(.open, ticket: ticket.id)
                    overlays.toast("Ticket reopened")
                } else {
                    store.setTicketStatus(.resolved, ticket: ticket.id)
                    overlays.toast("Ticket resolved")
                }
            }
            .buttonStyle(AdminButtonStyle(font: AdminFont.subheadlineBold))
            .frame(maxWidth: 96)
            .disabled(selected == nil)

            Button("Reply to User") {
                if let ticket = selected { showReply(for: ticket) }
            }
            .buttonStyle(AdminButtonStyle(prominent: true, font: AdminFont.subheadlineBold))
            .disabled(selected == nil)
        }
    }

    // MARK: - Sheets

    private func showReply(for ticket: SupportTicket) {
        overlays.sheet(title: "Reply") {
            AdminComposeSheet(
                placeholder: "Write your reply…",
                sendTitle: "Send",
                recipient: "\(ticket.requesterName) · \(ticket.code)"
            ) { message in
                store.reply(message, toTicket: ticket.id)
                overlays.toast("Reply sent")
            }
        }
    }

    private func showAddNote(for ticket: SupportTicket) {
        overlays.sheet(title: "Add note") {
            AdminComposeSheet(placeholder: "Write a note…", sendTitle: "Save note") { note in
                store.addNote(note, toTicket: ticket.id)
                overlays.toast("Note added")
            }
        }
    }

    private func showAssign(for ticket: SupportTicket) {
        overlays.sheet(title: "Assign ticket") {
            AssignTicketSheet(adminNames: store.adminNames, current: ticket.assignee) { name in
                store.assignTicket(ticket.id, to: name)
                overlays.toast("Ticket assigned")
            }
        }
    }
}

// MARK: - Assign ticket sheet

// "Assign to" field plus quick buttons with the admin names
private struct AssignTicketSheet: View {
    let adminNames: [String]
    let current: String?
    let onAssign: (String) -> Void

    @Environment(AdminOverlayCenter.self) private var overlays
    @State private var name = ""

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AdminTextField(placeholder: "Assign to", text: $name, capitalization: .words)
            if !adminNames.isEmpty {
                AdminFlowLayout {
                    ForEach(adminNames, id: \.self) { admin in
                        AdminFilterChip(title: admin, isSelected: trimmed == admin) {
                            name = admin
                        }
                    }
                }
            }
            AdminSheetButtons(primaryTitle: "Assign", isEnabled: !trimmed.isEmpty) {
                let assignee = trimmed
                overlays.dismiss()
                onAssign(assignee)
            }
        }
        .onAppear { name = current ?? "" }
    }
}

// MARK: - View model

// keeps the screen state (tab, search, priority filter, open card)
// and sorts tickets so high priority comes first, then the newest
@MainActor
@Observable
final class SupportTicketsViewModel {
    enum Tab: String, CaseIterable, Hashable {
        case all = "All"
        case open = "Open"
        case pending = "Pending"
        case resolved = "Resolved"

        var status: SupportTicket.Status? {
            switch self {
            case .all: nil
            case .open: .open
            case .pending: .pending
            case .resolved: .resolved
            }
        }
    }

    var tab: Tab = .all
    var searchText = ""
    var priorityFilter: AdminPriority?
    var expandedID: SupportTicket.ID?
    var toast: String?

    var isReplying = false
    var isAddingNote = false
    var isAssigning = false

    func tickets(from all: [SupportTicket]) -> [SupportTicket] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return all
            .filter { ticket in
                let tabMatches = tab.status.map { ticket.status == $0 } ?? true
                let priorityMatches = priorityFilter.map { ticket.priority == $0 } ?? true
                let searchMatches = query.isEmpty
                    || ticket.code.localizedCaseInsensitiveContains(query)
                    || ticket.title.localizedCaseInsensitiveContains(query)
                    || ticket.requesterName.localizedCaseInsensitiveContains(query)
                return tabMatches && priorityMatches && searchMatches
            }
            .sorted { lhs, rhs in
                if lhs.priority != rhs.priority {
                    return priorityRank(lhs.priority) < priorityRank(rhs.priority)
                }
                return lhs.submittedAt > rhs.submittedAt
            }
    }

    func toggle(_ id: SupportTicket.ID) {
        expandedID = expandedID == id ? nil : id
    }

    private func priorityRank(_ priority: AdminPriority) -> Int {
        switch priority {
        case .high: 0
        case .medium: 1
        case .low: 2
        }
    }
}
