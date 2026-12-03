//
//  MembersListView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The students in a channel. The tutor can remove a student.
//

import SwiftUI

struct MembersListView: View {
    @Bindable var viewModel: ChannelDetailViewModel
    @State private var memberToRemove: ChannelMemberModel?

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: "Members")

            if viewModel.isLoadingMembers {
                Spacer()
                ProgressView().tint(AppTheme.primary)
                Spacer()
            } else if viewModel.members.isEmpty {
                Spacer()
                EmptyStateCard(systemImage: "person.2", title: "No students yet",
                               message: "Share the join code \(viewModel.channel.joinCode) so students can join.")
                    .padding(.horizontal, AppTheme.screenPadding)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(viewModel.members) { member in
                            row(member)
                        }
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.vertical, AppTheme.spacing)
                }
            }
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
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
            Text(member.initials)
                .font(.subheadline.bold())
                .foregroundStyle(AppTheme.primary)
                .frame(width: 44, height: 44)
                .background(AppTheme.avatarFill, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(member.fullName).font(.headline).foregroundStyle(AppTheme.textPrimary)
                Text(member.handle).font(.subheadline).foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)

            Button {
                memberToRemove = member
            } label: {
                Image(systemName: "person.fill.xmark")
                    .foregroundStyle(AppTheme.error)
                    .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
            }
            .accessibilityLabel("Remove \(member.fullName)")
        }
        .padding(14)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
    }
}
