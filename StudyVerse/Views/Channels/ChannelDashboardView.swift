//
//  ChannelDashboardView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Tutor's view of one channel, laid out like the prototype: initials hero,
//  then Overview | Materials | Members tabs.
//

import SwiftUI

struct ChannelDashboardView: View {
    @State private var viewModel: ChannelDetailViewModel
    @State private var selectedMaterial: MaterialModel?
    /// The material screen open on top of this one (one route, so SwiftUI
    /// never mixes up "new material" and "open this material").
    @State private var route: MaterialRoute?

    enum MaterialRoute: Hashable {
        case new(UUID)          // a fresh key each time, so + always opens an empty upload screen
        case existing(String)   // material id
    }
    @State private var materialToDelete: MaterialModel?
    @State private var tab = 0
    @State private var materialSearch = ""

    init(channel: ChannelModel, tutor: UserModel) {
        _viewModel = State(initialValue: ChannelDetailViewModel(channel: channel, user: tutor))
    }

    private var channel: ChannelModel { viewModel.channel }

    private var studentCount: Int {
        viewModel.isLoadingMembers ? channel.memberCount : viewModel.members.count
    }

    private var filteredMaterials: [MaterialModel] {
        let query = materialSearch.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return viewModel.materials }
        return viewModel.materials.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            ChannelBackBar()

            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    ChannelHero(channel: channel, studentCount: studentCount)
                    ChannelTabBar(tabs: ["Overview", "Materials", "Members"], selection: $tab)

                    switch tab {
                    case 0:  overviewTab
                    case 1:  materialsTab
                    default: MembersListView(viewModel: viewModel, embedded: true)
                    }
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
        // Keep listening while a material screen is open on top of this one,
        // so new uploads, generated content and quizzes keep showing up.
        .onDisappear {
            if route == nil { viewModel.stopListening() }
        }
        .sheet(item: $selectedMaterial) { material in
            ExtractedPDFMaterialView(material: material)
        }
        .navigationDestination(item: $route) { route in
            switch route {
            case .new(let key):
                LessonMaterialView(channelVM: viewModel)
                    .id(key)
            case .existing(let id):
                LessonMaterialView(channelVM: viewModel, material: viewModel.material(id: id))
                    .id(id)
            }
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

    // MARK: Overview

    private var overviewTab: some View {
        VStack(spacing: AppTheme.spacing) {
            HStack(spacing: 10) {
                ChannelStatTile(value: "\(studentCount)", label: "Members")
                ChannelStatTile(value: "\(viewModel.materials.count)", label: "Materials")
                ChannelStatTile(value: "\(viewModel.quizzes.count)", label: "Quizzes")
            }

            if !channel.description.isEmpty {
                Text(channel.description)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            JoinCodeCard(code: channel.joinCode)
        }
    }

    // MARK: Materials

    private var materialsTab: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                ChannelSearchField(placeholder: "Search materials", text: $materialSearch)

                Button {
                    route = .new(UUID())
                } label: {
                    Image(systemName: "plus")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                        .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .accessibilityLabel("Upload material")
            }

            if viewModel.isLoadingMaterials {
                ProgressView().tint(AppTheme.primary).padding()
            } else if viewModel.materials.isEmpty {
                EmptyStateCard(systemImage: "tray", title: "No materials yet",
                               message: "Upload a PDF and Gemini will turn it into notes, a summary, flashcards and a quiz.")
            } else if filteredMaterials.isEmpty {
                Text("No materials match your search.")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.top, 8)
            } else {
                ForEach(filteredMaterials) { material in
                    MaterialRow(material: material,
                                onOpen: { open(material) },
                                onDelete: { materialToDelete = material })
                }
            }
        }
    }

    /// AI materials open the Upload · Generate · Assign screen; older ones show their text.
    private func open(_ material: MaterialModel) {
        if material.isAIMaterial, let id = material.id {
            route = .existing(id)
        } else {
            selectedMaterial = material
        }
    }
}
