//
//  JoinGroupView.swift
//  StudyVerse
//
//  Created by Noori on 22/11/2026.
//

import SwiftUI

struct JoinGroupView: View {
    @StateObject private var viewModel: JoinGroupViewModel
    @EnvironmentObject private var store: GroupStore
    @EnvironmentObject private var player: PlayerStore
    @State private var joinedGroup: GroupModel?
    @FocusState private var codeFocused: Bool

    init(code: String = "", error: JoinGroupViewModel.JoinError? = nil) {
        _viewModel = StateObject(wrappedValue: JoinGroupViewModel(code: code, error: error))
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                QuizScreenHeader(title: "Join Group")
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                ScrollView {
                    VStack(spacing: 20) {
                        intro
                        codeBoxes
                        messages
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                }
                .scrollDismissesKeyboard(.interactively)

                bottomButton
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
        }
        .foregroundStyle(Theme.indigo)
        .toolbar(.hidden, for: .navigationBar)
        .hidesFloatingTabBar()   // no navbar on this screen (team modifier)
        .onAppear {
            if !viewModel.hasError { codeFocused = true }
        }
        .navigationDestination(item: $joinedGroup) { group in
            LobbyView(groupID: group.id)
        }
    }

    // MARK: - Mascot + title
    private var intro: some View {
        VStack(spacing: 10) {
            MascotImage(size: 110)
            Text("A squad is waiting for you")
                .scaledFont(size: 22, weight: .bold)
            Text("Enter the 6-character code your friend shared.")
                .scaledFont(size: 15)
                .foregroundStyle(Theme.muted)
        }
        .multilineTextAlignment(.center)
    }

    // MARK: - The 6 code boxes (a hidden text field does the typing)
    private var codeBoxes: some View {
        ZStack {
            TextField("", text: $viewModel.code)
                .keyboardType(.asciiCapable)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .textContentType(.oneTimeCode)
                .focused($codeFocused)
                .opacity(0.001)
                .frame(height: 58)
                .accessibilityLabel("Invite code")

            HStack(spacing: 8) {
                ForEach(0..<JoinGroupViewModel.codeLength, id: \.self) { index in
                    CodeBox(
                        character: viewModel.boxes[index],
                        isNext: codeFocused && !viewModel.hasError && index == viewModel.code.count,
                        hasError: viewModel.hasError
                    )
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .onTapGesture { codeFocused = true }
    }

    // MARK: - Error / help text
    @ViewBuilder
    private var messages: some View {
        if viewModel.hasError {
            VStack(spacing: 6) {
                Label(viewModel.errorTitle, systemImage: "exclamationmark.circle")
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.error)
                Text(viewModel.errorDetail)
                    .scaledFont(size: 15, design: .serif)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
        } else {
            VStack(spacing: 10) {
                Text("Codes aren't case-sensitive.")
                    .scaledFont(size: 13)
                    .foregroundStyle(Theme.muted)
                Button {
                    viewModel.pasteFromClipboard()
                } label: {
                    Label("Paste code", systemImage: "doc.on.clipboard")
                        .scaledFont(size: 14, weight: .semibold)
                }
            }
        }
    }

    // MARK: - Join / Try again
    @ViewBuilder
    private var bottomButton: some View {
        if viewModel.hasError {
            Button("Try again") {
                viewModel.tryAgain()
                codeFocused = true
            }
            .buttonStyle(.primaryAction)
        } else {
            Button(viewModel.isJoining ? "Joining…" : "Join") {
                Task {
                    if let group = await viewModel.join(using: store, as: player.name) {
                        codeFocused = false
                        joinedGroup = group
                    }
                }
            }
            .buttonStyle(.primaryAction)
            .disabled(!viewModel.isComplete || viewModel.isJoining)
        }
    }
}

// MARK: - One code box
struct CodeBox: View {
    let character: String
    let isNext: Bool
    let hasError: Bool

    var body: some View {
        Text(character)
            .scaledFont(size: 24, weight: .bold)
            .foregroundStyle(hasError ? Theme.error : Theme.indigo)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(borderColor, lineWidth: isNext || hasError ? 2 : 1)
            )
    }

    private var background: Color {
        if hasError { return Theme.errorBackground }
        return character.isEmpty ? AppTheme.surface : Theme.mint
    }

    private var borderColor: Color {
        if hasError { return Theme.error }
        if isNext { return Theme.indigo }
        return Theme.cardBorder
    }
}

// MARK: - Previews (one for each screen in the doc)
#Preview("Join Group") {
    NavigationStack { JoinGroupView() }
        .environmentObject(GroupStore(groups: GroupModel.samples))
        .environmentObject(LibraryStore(quizzes: QuizModel.librarySamples))
        .environmentObject(PlayerStore())
}

#Preview("Invalid code") {
    NavigationStack { JoinGroupView(code: "ABC999", error: .notFound) }
        .environmentObject(GroupStore())
        .environmentObject(LibraryStore())
        .environmentObject(PlayerStore())
}
