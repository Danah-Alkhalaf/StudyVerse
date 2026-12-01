import SwiftUI

/// Details about the other person in a 1-to-1 chat. (Task: 24 Nov)
struct ContactInfoView: View {
    let userId: String

    @State private var user: ChatUser?
    @State private var isLoading = true

    var body: some View {
        content
            .navigationTitle("Contact Info")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                user = await ChatService.shared.fetchUser(id: userId)
                isLoading = false
            }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            ProgressView()
        } else if let user {
            List {
                Section {
                    VStack(spacing: 12) {
                        AvatarView(name: user.handle, size: 90)
                        Text(user.handle)
                            .font(.title2.bold())
                        if !user.role.isEmpty {
                            Text(user.role.capitalized)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }

                Section("Details") {
                    if !user.email.isEmpty {
                        LabeledContent("Email", value: user.email)
                    }
                    LabeledContent("Role", value: user.role.isEmpty ? "—" : user.role.capitalized)
                }

                // 29 Nov: add the "Report user" button in a new Section here.
            }
        } else {
            ContentUnavailableView(
                "Couldn't load contact",
                systemImage: "person.crop.circle.badge.exclamationmark",
                description: Text("Check your connection and try again.")
            )
        }
    }
}
