//
//  MessageSearchView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Group Info → Search: finds messages in the group by their text, a PDF's
//  name or a quiz's title. Tapping a result goes back to the conversation,
//  scrolled to that message.
//

import SwiftUI

struct MessageSearchView: View {
    let viewModel: ChatViewModel
    var onSelect: (String) -> Void          // message id

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var isFocused: Bool

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        let results = viewModel.searchMessages(query)

        NavigationStack {
            VStack(spacing: 12) {
                searchBar
                if trimmedQuery.isEmpty {
                    message("Search this group", "Find messages, PDFs and quizzes by typing a word.")
                } else if results.isEmpty {
                    message("No results for “\(trimmedQuery)”", "Try a different word.")
                } else {
                    list(results)
                }
            }
            .padding(.top, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Color.svSheet)
            .foregroundStyle(Color.svPurple)
            .navigationTitle("Search Messages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .tint(Color.svPurple)
        .onAppear { isFocused = true }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.svSecondary)
            TextField("Search messages", text: $query)
                .focused($isFocused)
                .submitLabel(.search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .foregroundStyle(Color.svSecondary)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
    }

    private func list(_ results: [MessageModel]) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Text("\(results.count) result\(results.count == 1 ? "" : "s")")
                    .font(.svMetaBold)
                    .foregroundStyle(Color.svSecondary)
                    .padding(.bottom, 4)
                ForEach(results) { result in
                    Button {
                        if let id = result.id { onSelect(id) }
                    } label: {
                        row(result)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows this message in the chat")
                    Divider()
                        .padding(.leading, AvatarSize.medium + 12)
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func row(_ result: MessageModel) -> some View {
        let handle = viewModel.handle(for: result.senderId)
        return HStack(alignment: .top, spacing: 12) {
            AvatarView(name: handle, size: AvatarSize.medium, avatar: viewModel.users[result.senderId]?.avatar)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(viewModel.isMine(result) ? "You" : handle)
                        .font(.svRowTitle)
                        .lineLimit(1)
                    Spacer()
                    if let time = result.timestamp {
                        Text(ChatRow.shortTime(time))
                            .font(.svMeta)
                            .foregroundStyle(Color.svSecondary)
                    }
                }
                Text(snippet(of: result.searchableText))
                    .font(.svRowSubtitle)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    /// The part of the message around the match, with the match in bold.
    private func snippet(of text: String) -> AttributedString {
        let line = text.replacingOccurrences(of: "\n", with: " ")
        guard let match = line.localizedStandardRange(of: trimmedQuery) else { return AttributedString(line) }

        let start = line.index(match.lowerBound, offsetBy: -30, limitedBy: line.startIndex) ?? line.startIndex
        var before = AttributedString((start > line.startIndex ? "…" : "") + String(line[start..<match.lowerBound]))
        before.foregroundColor = Color.svSecondary
        var found = AttributedString(String(line[match]))
        found.font = Font.svRowSubtitle.bold()
        var after = AttributedString(String(line[match.upperBound...]))
        after.foregroundColor = Color.svSecondary
        return before + found + after
    }

    private func message(_ title: String, _ detail: String) -> some View {
        ContentUnavailableView(title, systemImage: "magnifyingglass", description: Text(detail))
            .frame(maxHeight: .infinity)
    }
}
