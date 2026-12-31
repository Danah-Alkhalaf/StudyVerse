//
//  MembersListView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The students in a channel, with search. The tutor can remove a student.
//  `embedded: true` is the Members tab inside ChannelDashboardView;
//  `embedded: false` is the same list as its own screen.
//

import SwiftUI

struct MembersListView: View {
    @Bindable var viewModel: ChannelDetailViewModel
    var embedded = false

    @State private var memberToRemove: ChannelMemberModel?
    @State private var search = ""

    private var filtered: [ChannelMemberModel] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return viewModel.members }
        return viewModel.members.filter {
            $0.fullName.localizedCaseInsensitiveContains(query)
            || $0.username.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        if embedded {
            content
        } else {
            VStack(spacing: 0) {
                ChannelHeader(title: "Members")
                ScrollView {
                    content
                        .padding(.horizontal, AppTheme.screenPadding)
                        .padding(.vertical, AppTheme.spacing)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .studyverseBackground()
            .feedbackBanner($viewModel.banner)
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChannelSearchField(placeholder: "Search student", text: $search)

            if viewModel.isLoadingMembers {
                ProgressView().tint(AppTheme.primary)
                    .frame(maxWidth: .infinity).padding()
            } else if viewModel.members.isEmpty {
                EmptyStateCard(systemImage: "person.2", title: "No students yet",
                               message: "Share the join code \(viewModel.channel.joinCode) so students can join.")
            } else {
                Text("\(viewModel.members.count) student\(viewModel.members.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)

                if filtered.isEmpty {
                    Text("No students match your search.")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                } else {
                    VStack(spacing: 0) {
                        ForEach(filtered) { member in
                            row(member)
                            if member.id != filtered.last?.id {
                                Divider().overlay(AppTheme.primary.opacity(0.12))
                            }
                        }
                    }
                }
            }
        }
        .confirmationDialog("Remove \(memberToRemove?.fullName ?? "this student")?",
                            isPresented: Binding(get: { memberToRemove != nil },
                                                 set: { if !$0 { memberToRemove = nil } }),
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let member = memberToRemove { Task { await viewModel.remove(member) } }
                memberToRemove = nil
            }
            Button("Cancel", role: .cancel) { memberToRemove = nil }
        } message: {
            Text("They will lose access to this channel. They can rejoin with the code.")
        }
    }

    private func row(_ member: ChannelMemberModel) -> some View {
        HStack(spacing: 12) {
            // The student's saved avatar (initials until they make one). Member ids are their uids.
            SavedAvatarView(userID: member.id, size: 40) {
                ChannelInitialsCircle(text: member.initials, size: 40)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(member.fullName)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(member.handle)
                    .font(.caption)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)

            Button {
                memberToRemove = member
            } label: {
                Image(systemName: "person.fill.xmark")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.error)
                    .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
            }
            .accessibilityLabel("Remove \(member.fullName)")
        }
        .padding(.vertical, 8)
    }
}
