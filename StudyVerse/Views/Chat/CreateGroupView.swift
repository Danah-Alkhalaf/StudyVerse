import SwiftUI

/// Create Group, shown as a sheet: Step 1 Add Members → Step 2 Group Details. (Task: 28 Nov)
/// When the group is made, `onCreated` gets it so the chats list can open it.
struct CreateGroupView: View {
    let onCreated: (ChatModel) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = CreateGroupViewModel(currentUserId: CurrentUser.id)
    @State private var showDetails = false

    var body: some View {
        NavigationStack {
            AddMembersStep(viewModel: viewModel)
                .navigationTitle("Add Members")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Next") { showDetails = true }
                            .disabled(viewModel.selectedIds.isEmpty)
                    }
                }
                .navigationDestination(isPresented: $showDetails) {
                    GroupDetailsStep(viewModel: viewModel) { group in
                        onCreated(group)
                        dismiss()
                    }
                }
        }
        .tint(Color.svPurple)
        .task { await viewModel.load() }
    }
}

// MARK: - Step 1: Add Members

struct AddMembersStep: View {
    @Bindable var viewModel: CreateGroupViewModel
    var showsProgress = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if showsProgress {
                StepProgress(step: 1, total: 2)
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color.svSecondary)
                TextField("Search by name", text: $viewModel.searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 12))

            if !viewModel.selectedUsers.isEmpty {
                selectedChips
            }

            if viewModel.isLoading {
                ProgressView("Loading people…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.hasNoResults {
                ContentUnavailableView(
                    viewModel.searchText.isEmpty ? "No one to add yet" : "No results for “\(viewModel.searchText)”",
                    systemImage: "person.crop.circle.badge.questionmark"
                )
                .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if !viewModel.visibleSuggested.isEmpty {
                            memberSection("Suggested", users: viewModel.visibleSuggested)
                        }
                        if !viewModel.visibleTutors.isEmpty {
                            memberSection("Tutors", users: viewModel.visibleTutors)
                        }
                        if !viewModel.visibleStudents.isEmpty {
                            memberSection("All Students", users: viewModel.visibleStudents)
                        }
                    }
                    .padding(.bottom)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .padding(.horizontal)
        .foregroundStyle(Color.svPurple)
    }

    private var selectedChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.selectedUsers) { user in
                    HStack(spacing: 6) {
                        AvatarView(name: user.handle, size: AvatarSize.tiny, avatar: user.avatar)
                        Text(user.handle)
                            .font(.svMetaBold)
                        Button {
                            viewModel.toggle(user)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2.bold())
                        }
                        .accessibilityLabel("Remove \(user.handle)")
                    }
                    .padding(.leading, 4)
                    .padding(.trailing, 10)
                    .padding(.vertical, 4)
                    .background(Color.svTeal, in: Capsule())
                }
            }
        }
    }

    private func memberSection(_ title: String, users: [ChatUser]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.svSectionTitle)
                .padding(.bottom, 4)
            ForEach(users) { user in
                SelectableStudentRow(user: user, isSelected: viewModel.isSelected(user)) {
                    viewModel.toggle(user)
                }
            }
        }
    }
}

struct SelectableStudentRow: View {
    let user: ChatUser
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                AvatarView(name: user.handle, size: AvatarSize.medium, avatar: user.avatar)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(user.handle)
                            .font(.svRowTitle)
                        if user.isTutor {
                            Text("Tutor")
                                .font(.svBadge)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.svPurple, in: Capsule())
                        }
                    }
                    if !user.username.isEmpty && !user.fullName.isEmpty {
                        Text(user.fullName)
                            .font(.svRowSubtitle)
                            .foregroundStyle(Color.svSecondary)
                    }
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.svPurple : Color.svSecondary)
            }
            .foregroundStyle(Color.svPurple)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .overlay(alignment: .bottom) {
            Divider().padding(.leading, AvatarSize.medium + 12)
        }
    }
}

// MARK: - Step 2: Group Details

struct GroupDetailsStep: View {
    @Bindable var viewModel: CreateGroupViewModel
    let onCreated: (ChatModel) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                StepProgress(step: 2, total: 2)

                // Group photo (optional), saved small inside the group document
                GroupPhotoPicker(photo: viewModel.photo,
                                 size: 80,
                                 isLoading: viewModel.isLoadingPhoto,
                                 error: viewModel.photoError,
                                 onPick: { item in Task { await viewModel.setPhoto(from: item) } },
                                 onRemove: { viewModel.photo = nil })
                    .frame(maxWidth: .infinity)

                nameField

                if viewModel.currentUserIsTutor {
                    Toggle(isOn: $viewModel.tutorsOnly) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Only tutors can post")
                                .font(.subheadline.weight(.semibold))
                            Text("Students can read but not reply")
                                .font(.caption)
                                .foregroundStyle(Color.svSecondary)
                        }
                    }
                    .tint(Color.svPurple)
                    Divider()
                }

                Text("Members (\(viewModel.selectedUsers.count + 1))")
                    .font(.svSectionTitle)

                VStack(spacing: 0) {
                    GroupMemberRow(
                        title: "You",
                        avatarName: viewModel.me?.handle ?? "Me",
                        isTutor: viewModel.currentUserIsTutor,
                        isAdmin: true,
                        avatar: viewModel.me?.avatar
                    )
                    ForEach(viewModel.selectedUsers) { user in
                        GroupMemberRow(title: user.handle, avatarName: user.handle, isTutor: user.isTutor, isAdmin: false,
                                       avatar: user.avatar)
                    }
                }
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .foregroundStyle(Color.svPurple)
        .navigationTitle("Group Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if viewModel.isCreating {
                    ProgressView()
                } else {
                    Button("Create") {
                        Task {
                            if let group = await viewModel.create() {
                                onCreated(group)
                            }
                        }
                    }
                }
            }
        }
        .studyPopup(isPresented: errorBinding,
                    icon: "exclamationmark.triangle",
                    title: "Something went wrong",
                    message: viewModel.errorMessage ?? "",
                    actionTitle: "OK",
                    cancelTitle: nil)
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Group name")
                .font(.subheadline.weight(.semibold))
            TextField("e.g. IT8108 Study Group", text: $viewModel.groupName)
                .padding(12)
                .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(viewModel.nameError == nil ? Color.clear : Color.red, lineWidth: 1)
                )
                .onChange(of: viewModel.groupName) { _, newValue in
                    if newValue.count > CreateGroupViewModel.maxNameLength {
                        viewModel.groupName = String(newValue.prefix(CreateGroupViewModel.maxNameLength))
                    }
                    viewModel.nameError = nil
                }
            HStack {
                if let error = viewModel.nameError {
                    Label(error, systemImage: "exclamationmark.circle")
                        .foregroundStyle(.red)
                }
                Spacer()
                Text("\(viewModel.groupName.count)/\(CreateGroupViewModel.maxNameLength)")
                    .foregroundStyle(Color.svSecondary)
            }
            .font(.caption)
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }
}

// MARK: - Small shared pieces

struct GroupMemberRow: View {
    let title: String
    let avatarName: String
    let isTutor: Bool
    let isAdmin: Bool
    var avatar: AvatarConfig? = nil

    var body: some View {
        HStack(spacing: 10) {
            AvatarView(name: avatarName, size: AvatarSize.medium, avatar: avatar)
            Text(title)
                .font(.svRowTitle)
            if isTutor {
                ChatBadge(text: "Tutor", filled: true)
            }
            if isAdmin {
                ChatBadge(text: "Group Admin", filled: false)
            }
            Spacer()
        }
        .foregroundStyle(Color.svPurple)
        .padding(.vertical, 8)
    }
}

struct ChatBadge: View {
    let text: String
    let filled: Bool

    var body: some View {
        Text(text)
            .font(.svBadge)
            .foregroundStyle(filled ? Color.white : Color.svPurple)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(filled ? Color.svPurple : Color.svTeal, in: Capsule())
    }
}

struct StepProgress: View {
    let step: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Step \(step) of \(total)")
                .font(.caption)
                .foregroundStyle(Color.svSecondary)
            HStack(spacing: 4) {
                ForEach(1...total, id: \.self) { index in
                    Capsule()
                        .fill(index <= step ? Color.svPurple : Color.svTeal)
                        .frame(height: 4)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step) of \(total)")
    }
}

// MARK: - Add Members to an existing group (from Group Info)

struct AddGroupMembersView: View {
    let existingMemberIds: [String]
    let onAdd: ([String]) async -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = CreateGroupViewModel(currentUserId: CurrentUser.id)
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            AddMembersStep(viewModel: viewModel, showsProgress: false)
                .navigationTitle("Add Members")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        if isAdding {
                            ProgressView()
                        } else {
                            Button("Add") {
                                Task {
                                    isAdding = true
                                    let added = await onAdd(viewModel.selectedIds)
                                    isAdding = false
                                    if added {
                                        dismiss()
                                    } else {
                                        errorMessage = "Couldn't add members. Check your connection and try again."
                                    }
                                }
                            }
                            .disabled(viewModel.selectedIds.isEmpty)
                        }
                    }
                }
                .studyPopup(isPresented: errorBinding,
                            icon: "exclamationmark.triangle",
                            title: "Something went wrong",
                            message: errorMessage ?? "",
                            actionTitle: "OK",
                            cancelTitle: nil)
        }
        .tint(Color.svPurple)
        .task {
            await viewModel.load()
            viewModel.exclude(existingMemberIds)
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }
}
