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
    // Edit / archive / delete the channel (tutor)
    @State private var showsEdit = false
    @State private var confirmsArchive = false
    @State private var confirmsDelete = false
    @Environment(\.dismiss) private var dismiss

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
            ChannelBackBar {
                channelMenu
            }

            ScrollView {
                VStack(spacing: AppTheme.spacing) {
                    if channel.isArchived { archivedBanner }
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
        .sheet(isPresented: $showsEdit) {
            EditChannelSheet(viewModel: viewModel)
        }
        .confirmationDialog(channel.isArchived ? "Restore this channel?" : "Archive this channel?",
                            isPresented: $confirmsArchive, titleVisibility: .visible) {
            Button(channel.isArchived ? "Restore" : "Archive") {
                Task { await viewModel.setArchived(!channel.isArchived) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(channel.isArchived
                 ? "Students will see it again and can join with code \(channel.joinCode)."
                 : "Students won't see it and the join code stops working. Nothing is deleted, and you can restore it later.")
        }
        .alert("Delete \(channel.name)?", isPresented: $confirmsDelete) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                Task {
                    if await viewModel.deleteChannel() { dismiss() }
                }
            }
        } message: {
            Text("This removes its materials, quizzes, results and members for good. It can't be undone.")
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

    // MARK: Channel menu (tutor)

    @ViewBuilder
    private var channelMenu: some View {
        if viewModel.isTutor {
            Menu {
                Button("Edit channel", systemImage: "pencil") { showsEdit = true }
                Button(channel.isArchived ? "Restore channel" : "Archive channel",
                       systemImage: channel.isArchived ? "tray.and.arrow.up" : "archivebox") {
                    confirmsArchive = true
                }
                Button("Delete channel", systemImage: "trash", role: .destructive) { confirmsDelete = true }
            } label: {
                Group {
                    if viewModel.isSavingChannel {
                        ProgressView().tint(AppTheme.primary)
                    } else {
                        Image(systemName: "ellipsis")
                            .font(.headline)
                            .foregroundStyle(AppTheme.primary)
                    }
                }
                .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                .background(AppTheme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .disabled(viewModel.isSavingChannel)
            .accessibilityLabel("Channel options")
        }
    }

    private var archivedBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "archivebox.fill")
            Text("Archived: students can't see this channel and the join code is off.")
                .font(.footnote.weight(.semibold))
            Spacer(minLength: 0)
            Button("Restore") { confirmsArchive = true }
                .font(.footnote.weight(.bold))
        }
        .foregroundStyle(AppTheme.primary)
        .padding(12)
        .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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

// MARK: - Edit channel

/// Rename the channel or change its description.
private struct EditChannelSheet: View {
    let viewModel: ChannelDetailViewModel
    @State private var name: String
    @State private var description: String
    @Environment(\.dismiss) private var dismiss

    init(viewModel: ChannelDetailViewModel) {
        self.viewModel = viewModel
        _name = State(initialValue: viewModel.channel.name)
        _description = State(initialValue: viewModel.channel.description)
    }

    private var nameError: String? {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Enter a channel name" : nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    InputField(label: "Channel name", placeholder: "e.g. Section A – Sunday",
                               text: $name, error: nameError, capitalization: .words)
                    InputField(label: "Description (optional)", placeholder: "What is this channel for?",
                               text: $description, capitalization: .sentences)

                    PrimaryButton(title: "Save Changes", isLoading: viewModel.isSavingChannel) {
                        Task {
                            if await viewModel.updateChannel(name: name, description: description) { dismiss() }
                        }
                    }
                    .disabled(nameError != nil)
                    .padding(.top, 8)
                }
                .padding(AppTheme.screenPadding)
            }
            .studyverseBackground()
            .navigationTitle("Edit Channel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
