//
//  ChannelDashboardView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Tutor's view of one channel: join code, members, and uploaded materials.
//

import SwiftUI

struct ChannelDashboardView: View {
    @State private var viewModel: ChannelDetailViewModel
    @State private var browserItem: SafariItem?
    @State private var materialToDelete: MaterialModel?

    init(channel: ChannelModel, tutor: UserModel) {
        _viewModel = State(initialValue: ChannelDetailViewModel(channel: channel, user: tutor))
    }

    private var channel: ChannelModel { viewModel.channel }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: channel.name)

            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    info
                    JoinCodeCard(code: channel.joinCode)
                    membersLink
                    materialsSection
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
        .confirmationDialog("Delete this material?",
                            isPresented: Binding(get: { materialToDelete != nil },
                                                 set: { if !$0 { materialToDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let material = materialToDelete { Task { await viewModel.delete(material) } }
                materialToDelete = nil
            }
            Button("Cancel", role: .cancel) { materialToDelete = nil }
        } message: {
            Text("Students will no longer see it.")
        }
    }

    // MARK: Sections

    private var info: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(channel.courseCode.isEmpty ? channel.courseName : "\(channel.courseCode) · \(channel.courseName)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
            if !channel.description.isEmpty {
                Text(channel.description)
                    .font(.body)
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var membersLink: some View {
        NavigationLink {
            MembersListView(viewModel: viewModel)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "person.2.fill")
                    .font(.title3)
                    .foregroundStyle(AppTheme.primary)
                    .frame(width: 44, height: 44)
                    .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Members").font(.headline).foregroundStyle(AppTheme.textPrimary)
                    Text("\(viewModel.isLoadingMembers ? channel.memberCount : viewModel.members.count) student(s)")
                        .font(.subheadline).foregroundStyle(AppTheme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(14)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
    }

    private var materialsSection: some View {
        VStack(spacing: 10) {
            HStack {
                SectionTitle(text: "Materials")
                NavigationLink {
                    MaterialUploadView(viewModel: viewModel)
                } label: {
                    Label("Upload", systemImage: "arrow.up.doc.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(minHeight: AppTheme.minTapSize)
                        .background(AppTheme.primary, in: Capsule())
                }
            }

            if viewModel.isLoadingMaterials {
                ProgressView().tint(AppTheme.primary).padding()
            } else if viewModel.materials.isEmpty {
                EmptyStateCard(systemImage: "tray", title: "No materials yet",
                               message: "Upload a PDF, slides or notes for your students.")
            } else {
                ForEach(viewModel.materials) { material in
                    MaterialRow(material: material,
                                onOpen: { open(material) },
                                onDelete: { materialToDelete = material })
                }
            }
        }
    }

    private func open(_ material: MaterialModel) {
        if let url = URL(string: material.fileURL) { browserItem = SafariItem(url: url) }
    }
}
