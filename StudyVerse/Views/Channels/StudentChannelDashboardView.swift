//
//  StudentChannelDashboardView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  What a student sees inside a channel they joined: the tutor's materials.
//

import SwiftUI

struct StudentChannelDashboardView: View {
    @State private var viewModel: ChannelDetailViewModel
    @State private var browserItem: SafariItem?
    @State private var confirmsLeave = false
    @Environment(\.dismiss) private var dismiss

    init(channel: ChannelModel, student: UserModel) {
        _viewModel = State(initialValue: ChannelDetailViewModel(channel: channel, user: student))
    }

    private var channel: ChannelModel { viewModel.channel }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: channel.name)

            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    info
                    materialsSection
                    SecondaryButton(title: "Leave Channel", isOutline: true) { confirmsLeave = true }
                        .padding(.top, 8)
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, AppTheme.spacing)
                .padding(.bottom, 80)
            }
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { viewModel.startListening() }
        .onDisappear { viewModel.stopListening() }
        .sheet(item: $browserItem) { item in
            SafariView(url: item.url).ignoresSafeArea()
        }
        .alert("Leave this channel?", isPresented: $confirmsLeave) {
            Button("Cancel", role: .cancel) {}
            Button("Leave", role: .destructive) {
                Task { if await viewModel.leave() { dismiss() } }
            }
        } message: {
            Text("You can rejoin later with the join code.")
        }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(channel.courseCode.isEmpty ? channel.courseName : "\(channel.courseCode) · \(channel.courseName)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
            Text("Tutor: \(channel.tutorName)")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
            if !channel.description.isEmpty {
                Text(channel.description)
                    .font(.body)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var materialsSection: some View {
        VStack(spacing: 10) {
            SectionTitle(text: "Tutor's materials")

            if viewModel.isLoadingMaterials {
                ProgressView().tint(AppTheme.primary).padding()
            } else if viewModel.materials.isEmpty {
                EmptyStateCard(systemImage: "tray", title: "Nothing here yet",
                               message: "Your tutor hasn't shared any material in this channel.")
            } else {
                ForEach(viewModel.materials) { material in
                    MaterialRow(material: material) {
                        if let url = URL(string: material.fileURL) { browserItem = SafariItem(url: url) }
                    }
                }
            }
        }
    }
}
