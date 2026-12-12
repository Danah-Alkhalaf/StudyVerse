//
//  StudentChannelDashboardView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  What a student sees inside a channel they joined. Same layout as the
//  tutor's dashboard (initials hero + tabs), but read-only: Overview | Materials.
//

import SwiftUI

struct StudentChannelDashboardView: View {
    @State private var viewModel: ChannelDetailViewModel
    @State private var selectedMaterial: MaterialModel?
    @State private var openedMaterialId: String?
    @State private var confirmsLeave = false
    @State private var tab = 0
    @State private var materialSearch = ""
    @Environment(\.dismiss) private var dismiss

    init(channel: ChannelModel, student: UserModel) {
        _viewModel = State(initialValue: ChannelDetailViewModel(channel: channel, user: student))
    }

    private var channel: ChannelModel { viewModel.channel }

    private var filteredMaterials: [MaterialModel] {
        let query = materialSearch.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return viewModel.visibleMaterials }
        return viewModel.visibleMaterials.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            ChannelBackBar()

            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    ChannelHero(channel: channel, studentCount: channel.memberCount)
                    ChannelTabBar(tabs: ["Overview", "Materials"], selection: $tab)

                    if tab == 0 { overviewTab } else { materialsTab }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, 8)
                .padding(.bottom, 80)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .studyverseBackground()
        .feedbackBanner($viewModel.banner)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { viewModel.startListening() }
        .onDisappear {
            if openedMaterialId == nil { viewModel.stopListening() }
        }
        .sheet(item: $selectedMaterial) { material in
            ExtractedPDFMaterialView(material: material)
        }
        .navigationDestination(item: $openedMaterialId) { id in
            StudentMaterialView(viewModel: viewModel, materialId: id)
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

    // MARK: Overview

    private var overviewTab: some View {
        VStack(spacing: AppTheme.spacing) {
            HStack(spacing: 10) {
                ChannelStatTile(value: "\(channel.memberCount)", label: "Members")
                ChannelStatTile(value: "\(viewModel.visibleMaterials.count)", label: "Materials")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Tutor")
                    .font(.footnote.bold())
                    .foregroundStyle(AppTheme.textSecondary)
                Text(channel.tutorName)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppTheme.textPrimary)
                if !channel.description.isEmpty {
                    Text(channel.description)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.top, 2)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            SecondaryButton(title: "Leave Channel", isOutline: true) { confirmsLeave = true }
                .padding(.top, 8)
        }
    }

    // MARK: Materials

    private var materialsTab: some View {
        VStack(spacing: 10) {
            ChannelSearchField(placeholder: "Search materials", text: $materialSearch)

            if viewModel.isLoadingMaterials {
                ProgressView().tint(AppTheme.primary).padding()
            } else if viewModel.visibleMaterials.isEmpty {
                EmptyStateCard(systemImage: "tray", title: "Nothing here yet",
                               message: "Your tutor hasn't shared any material in this channel.")
            } else if filteredMaterials.isEmpty {
                Text("No materials match your search.")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.top, 8)
            } else {
                ForEach(filteredMaterials) { material in
                    MaterialRow(material: material) {
                        // AI materials open Notes | Summary | Cards | Quiz.
                        // Older materials (text only) still open the extracted text.
                        if material.isAIMaterial, let id = material.id {
                            openedMaterialId = id
                        } else {
                            selectedMaterial = material
                        }
                    }
                }
            }
        }
    }
}
