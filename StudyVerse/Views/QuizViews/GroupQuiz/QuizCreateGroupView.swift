//
//  QuizCreateGroupView.swift
//  StudyVerse
//

import SwiftUI

/// Screen 6: name a group, pick a quiz from the library, and share the invite code.
struct QuizCreateGroupView: View {
    @StateObject private var viewModel: QuizCreateGroupViewModel
    @EnvironmentObject private var store: GroupStore
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var createdGroup: GroupModel?
    @State private var isCreating = false
    @State private var createError: String?
    /// How many letters of the code have "arrived" (for the fill-in animation).
    @State private var revealedCount = 0
    @FocusState private var nameFocused: Bool

    init(showNameError: Bool = false) {
        _viewModel = StateObject(wrappedValue: QuizCreateGroupViewModel(showNameError: showNameError))
    }

    private var isCodeReady: Bool {
        !viewModel.inviteCode.isEmpty && revealedCount >= viewModel.codeCharacters.count
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                QuizScreenHeader(title: "Create Group")
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        nameSection
                        quizSection
                        if !library.isEmpty {
                            LiveModeToggle(isOn: $viewModel.isLive)
                            codeSection
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)

                Button(isCreating ? "Creating…" : "Create") { create() }
                    .buttonStyle(.primaryAction)
                    .disabled(!viewModel.canCreate || !isCodeReady || isCreating)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
        .onAppear { viewModel.prepare(library: library, groups: store) }
        .task(id: viewModel.inviteCode) {
            await revealCode()
        }
        .navigationDestination(item: $createdGroup) { group in
            LobbyView(groupID: group.id)
        }
        .alert("Couldn't create the group", isPresented: Binding(
            get: { createError != nil },
            set: { if !$0 { createError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(createError ?? "")
        }
    }

    // MARK: - Group name
    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Group name")
                .font(.system(size: 18, weight: .bold))

            TextField("e.g. SQL Study Squad", text: $viewModel.groupName)
                .font(.system(size: 17))
                .focused($nameFocused)
                .submitLabel(.done)
                .textInputAutocapitalization(.words)
                .padding(.horizontal, 16)
                .frame(height: 56)
                .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(viewModel.showNameError ? CreateGroupColors.error : Theme.cardBorder,
                                lineWidth: viewModel.showNameError ? 1.5 : 1)
                )

            if viewModel.showNameError {
                Label("Give your group a name", systemImage: "exclamationmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(CreateGroupColors.error)
            }
        }
        .animation(.easeOut(duration: 0.2), value: viewModel.showNameError)
    }

    // MARK: - Choose a quiz (from the library)
    private var quizSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Choose a quiz")
                    .font(.system(size: 18, weight: .bold))
                Spacer()
                Text("From your library")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.muted)
            }

            if library.isEmpty {
                NoSavedQuizzesCard()
            } else {
                VStack(spacing: 10) {
                    ForEach(library.quizzes) { quiz in
                        QuizChoiceRow(
                            quiz: quiz,
                            isSelected: viewModel.selectedQuizID == quiz.id
                        ) {
                            viewModel.select(quiz)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Invite code + Copy / Share
    private var codeSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Invite code")
                    .font(.system(size: 18, weight: .bold))
                Spacer()
                Button {
                    viewModel.newCode(groups: store)
                } label: {
                    Label("New code", systemImage: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                }
                .disabled(!isCodeReady)
                .accessibilityHint("Makes a different random code")
            }

            HStack(spacing: 10) {
                ForEach(0..<QuizCreateGroupViewModel.codeLength, id: \.self) { index in
                    InviteCodeTile(character: index < revealedCount ? character(at: index) : nil)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isCodeReady
                                ? "Invite code \(viewModel.codeCharacters.joined(separator: " "))"
                                : "Making invite code")

            HStack(spacing: 36) {
                Button {
                    viewModel.copyCode()
                } label: {
                    Label(viewModel.didCopy ? "Copied!" : "Copy",
                          systemImage: viewModel.didCopy ? "checkmark" : "doc.on.doc.fill")
                        .font(.system(size: 17, weight: .bold))
                }
                .sensoryFeedback(.success, trigger: viewModel.didCopy) { _, copied in copied }

                ShareLink(item: viewModel.shareMessage) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.system(size: 17, weight: .bold))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.indigo)
            .disabled(!isCodeReady)
            .opacity(isCodeReady ? 1 : 0.4)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)

            Text("Friends enter this code on the Join Group screen.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity)
        }
    }

    private func character(at index: Int) -> String? {
        let characters = viewModel.codeCharacters
        return characters.indices.contains(index) ? characters[index] : nil
    }

    // MARK: - Fill the code in, one letter at a time
    private func revealCode() async {
        let count = viewModel.codeCharacters.count
        revealedCount = 0
        guard count > 0 else { return }

        if reduceMotion {
            revealedCount = count
            return
        }

        for step in 1...count {
            try? await Task.sleep(nanoseconds: 110_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.18)) {
                revealedCount = step
            }
        }
    }

    // MARK: - Create
    /// Saves the group online, then opens its lobby.
    private func create() {
        nameFocused = false
        guard let group = viewModel.createGroup(hostID: store.userID,
                                                hostName: player.name,
                                                library: library) else { return }
        isCreating = true
        Task {
            do {
                createdGroup = try await store.create(group)
            } catch {
                createError = error.localizedDescription
            }
            isCreating = false
        }
    }
}

// MARK: - Error red for this screen
private enum CreateGroupColors {
    static var error: Color { Color(light: "#B3261E", dark: "#FF8A80") }
}

// MARK: - One letter of the invite code (same look as the Join Group boxes)
/// Empty = white with a light-blue outline. Filled = blue.
struct InviteCodeTile: View {
    let character: String?

    private var isFilled: Bool { character != nil }

    var body: some View {
        Text(character ?? " ")
            .font(.system(size: 26, weight: .bold))
            .foregroundStyle(Theme.indigo)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(isFilled ? Theme.mint : AppTheme.surface,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.cardBorder, lineWidth: 1.5)
            )
            .scaleEffect(isFilled ? 1 : 0.96)
    }
}

// MARK: - One quiz to choose (selected = blue + purple check, others = white)
struct QuizChoiceRow: View {
    let quiz: QuizModel
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(quiz.title)
                        .font(.system(size: 17, weight: .bold))
                    Text(detail)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                ZStack {
                    if isSelected {
                        Circle()
                            .fill(Theme.indigo)
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                    } else {
                        Circle()
                            .stroke(Theme.indigo, lineWidth: 1.5)
                    }
                }
                .frame(width: 28, height: 28)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? Theme.mint : AppTheme.surface,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.cardBorder, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.15), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var detail: String {
        let count = quiz.questionCount == 1 ? "1 question" : "\(quiz.questionCount) questions"
        return quiz.materialName.isEmpty ? count : "\(count) · from \(quiz.materialName)"
    }
}

// MARK: - Empty library (no card background)
/// Quizzes come from the student's lessons, so this points them to the Courses tab.
struct NoSavedQuizzesCard: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "books.vertical")
                .font(.system(size: 24, weight: .semibold))
                .frame(width: 60, height: 60)
                .background(Theme.mint, in: Circle())

            Text("No saved quizzes")
                .font(.system(size: 18, weight: .bold))

            Text("Upload a PDF to one of your courses in the Courses tab. The quiz made from it will show up here, ready for a group.")
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}

// MARK: - Previews (sample data only shows here, never in the app)
#Preview("Create Group") {
    NavigationStack { QuizCreateGroupView() }
        .environmentObject(GroupStore())
        .environmentObject(LibraryStore(quizzes: [QuizModel.sample] + QuizModel.librarySamples))
        .environmentObject(PlayerStore())
}

#Preview("Name missing") {
    NavigationStack { QuizCreateGroupView(showNameError: true) }
        .environmentObject(GroupStore())
        .environmentObject(LibraryStore(quizzes: [QuizModel.sample] + QuizModel.librarySamples))
        .environmentObject(PlayerStore())
}

#Preview("No saved quizzes") {
    NavigationStack { QuizCreateGroupView() }
        .environmentObject(GroupStore())
        .environmentObject(LibraryStore())
        .environmentObject(PlayerStore())
}
