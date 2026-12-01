//
//  ContentView.swift
//  StudyVerse
//
//  Created by Danah Alkhalaf on 25/11/2026.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        // TEMP (Malak): show the chat screens for testing. Undo before merging.
        NavigationStack {
            ChatsListView()
                .navigationTitle("Communication")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    // In the real app, Dana's Communication header has this button
                    NavigationLink {
                        NewMessageView()
                    } label: {
                        Image(systemName: "plus.bubble")
                    }
                    .accessibilityLabel("New message")
                }
        }
    }
}

#Preview {
    ContentView()
}
