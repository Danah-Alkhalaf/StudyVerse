//
//  CompanionChatView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The chat with the user's pet (opened from CompanionButton). The pet only
//  answers questions about StudyVerse and the user's own materials: the PDFs
//  in their channels and courses (CompanionLibraryService). The books chip at
//  the top picks all materials or one of them; on a material screen the pet
//  starts with that material.
//

import SwiftUI
import Combine

struct CompanionChatView: View {
    @Bindable var companion: CompanionViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            materialChip
            messageList
            inputBar
        }
        .studyverseBackground()
        .task {
            await companion.loadLibrary()
            await companion.refreshPet()
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            PetView(pet: companion.pet, size: 56)

            VStack(alignment: .leading, spacing: 2) {
                Text(companion.petName)
                    .font(.title3.bold())
                    .foregroundStyle(AppTheme.textPrimary)
                Text(companion.isThinking ? "Thinking…" : "Your StudyVerse companion")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer()

            Menu {
                Button("Replay the tour", systemImage: "map") { companion.replayTour() }
                Button("Clear chat", systemImage: "trash") { companion.clearChat() }
            } label: {
                circleIcon("ellipsis")
            }
            .accessibilityLabel("More options")

            Button { dismiss() } label: { circleIcon("xmark") }
                .accessibilityLabel("Close")
        }
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 20)
        .padding(.bottom, 8)
    }

    private func circleIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.headline)
            .foregroundStyle(AppTheme.primary)
            .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
            .background(AppTheme.surface.opacity(0.7), in: Circle())
    }

    // MARK: Materials picker

    /// Shows what the pet is answering from; tap to pick one material or all of them.
    private var materialChip: some View {
        Menu {
            if companion.screenMaterial != nil {
                pickerButton("This screen", systemImage: "doc.viewfinder",
                             isOn: companion.focus == .automatic) { companion.focus = .automatic }
            }
            pickerButton("All my materials", systemImage: "books.vertical",
                         isOn: companion.focus == .all
                            || (companion.focus == .automatic && companion.screenMaterial == nil)) {
                companion.focus = .all
            }

            ForEach(companion.libraryGroups, id: \.name) { group in
                Section(group.name) {
                    ForEach(group.sources) { source in
                        pickerButton(source.title,
                                     systemImage: source.kind == .channel ? "person.2" : "book",
                                     isOn: companion.isFocused(on: source)) {
                            companion.focus = .source(source.id)
                        }
                    }
                }
            }

            Divider()
            Button("Refresh materials", systemImage: "arrow.clockwise") {
                Task { await companion.loadLibrary(force: true) }
            }
        } label: {
            HStack(spacing: 8) {
                if companion.isLoadingLibrary {
                    ProgressView().controlSize(.small).tint(AppTheme.primary)
                } else {
                    Image(systemName: "books.vertical.fill")
                }
                Text(companion.libraryError ?? "Answering from: \(companion.focusTitle)")
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(AppTheme.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(AppTheme.cardInner, in: Capsule())
        }
        .accessibilityLabel("Answering from \(companion.focusTitle). Change material")
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.bottom, 6)
    }

    private func pickerButton(_ title: String, systemImage: String, isOn: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: isOn ? "checkmark" : systemImage)
        }
    }

    // MARK: Messages

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(companion.messages) { message in
                        bubble(message).id(message.id)
                    }
                    if companion.isThinking {
                        thinkingBubble.id("thinking")
                    }
                    if companion.messages.count <= 2 && !companion.isAnswering {
                        suggestionList
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: companion.messages.count) { _, _ in
                withAnimation { proxy.scrollTo(companion.messages.last?.id, anchor: .bottom) }
            }
            .onChange(of: companion.messages.last?.text) { _, _ in
                            proxy.scrollTo(companion.messages.last?.id, anchor: .bottom)
                        }
                        .onChange(of: companion.isThinking) { _, thinking in
                if thinking { withAnimation { proxy.scrollTo("thinking", anchor: .bottom) } }
            }
        }
    }

    private func bubble(_ message: CompanionMessage) -> some View {
        let isUser = message.sender == .user
        return HStack(alignment: .bottom, spacing: 8) {
            if isUser { Spacer(minLength: 40) }
            if !isUser { PetView(pet: companion.pet, size: 34) }

            Text(message.text)
                .font(.body)
                .foregroundStyle(isUser ? .white : AppTheme.textPrimary)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    isUser ? AppTheme.primary : (message.isRefusal ? AppTheme.cardInner : AppTheme.card),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            if !isUser { Spacer(minLength: 40) }
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isUser ? "You: \(message.text)" : "\(companion.petName): \(message.text)")
    }

    private var thinkingBubble: some View {
        HStack(alignment: .bottom, spacing: 8) {
            PetView(pet: companion.pet, size: 34)
            ThinkingDots()
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Spacer()
        }
        .accessibilityLabel("\(companion.petName) is thinking")
    }

    private var suggestionList: some View {
        VStack(alignment: .trailing, spacing: 8) {
            ForEach(companion.suggestions, id: \.self) { suggestion in
                Button {
                    Task { await companion.send(suggestion) }
                } label: {
                    Text(suggestion)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.primary)
                        .multilineTextAlignment(.trailing)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .overlay(Capsule().stroke(AppTheme.primary.opacity(0.4), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.top, 4)
    }

    // MARK: Input

    private var inputBar: some View {
        HStack(spacing: 10) {
            TextField("Ask \(companion.petName)…", text: $companion.draft, axis: .vertical)
                .lineLimit(1...4)
                .focused($isInputFocused)
                .submitLabel(.send)
                .onSubmit { Task { await companion.send() } }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            Button {
                Task { await companion.send() }
            } label: {
                Image(systemName: "arrow.up")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
                    .background(companion.canSend ? AppTheme.primary : AppTheme.primary.opacity(0.35), in: Circle())
            }
            .disabled(!companion.canSend)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }
}

/// Three dots that bounce while the pet is thinking.
private struct ThinkingDots: View {
    @State private var phase = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let timer = Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(AppTheme.primary.opacity(phase == index ? 0.9 : 0.35))
                    .frame(width: 8, height: 8)
                    .offset(y: phase == index && !reduceMotion ? -3 : 0)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: phase)
        .onReceive(timer) { _ in phase = (phase + 1) % 3 }
    }
}
