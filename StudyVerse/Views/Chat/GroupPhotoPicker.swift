//
//  GroupPhotoPicker.swift
//  StudyVerse
//
//  Owner: Malak
//
//  The round group photo with a pencil badge. Tap it to pick a photo from
//  the library; "Remove photo" appears once one is set. Used in Create Group
//  (step 2) and in Group Info for admins.
//

import SwiftUI
import PhotosUI

struct GroupPhotoPicker: View {
    let photo: String?
    var size: CGFloat = AvatarSize.large
    var isLoading = false
    var error: String?
    var onPick: (PhotosPickerItem) -> Void
    var onRemove: () -> Void

    @State private var item: PhotosPickerItem?

    private var hasPhoto: Bool { GroupPhoto.image(from: photo) != nil }

    var body: some View {
        VStack(spacing: 6) {
            PhotosPicker(selection: $item, matching: .images) {
                ZStack(alignment: .bottomTrailing) {
                    if let image = GroupPhoto.image(from: photo) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: size, height: size)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: "camera")
                            .font(.title2)
                            .foregroundStyle(Color.svPurple)
                            .frame(width: size, height: size)
                            .background(Color.svTeal, in: Circle())
                    }

                    Image(systemName: hasPhoto ? "pencil" : "plus")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Color.svPurple, in: Circle())
                        .overlay(Circle().stroke(AppTheme.surface, lineWidth: 2))
                }
                .overlay {
                    if isLoading {
                        ProgressView()
                            .frame(width: size, height: size)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(isLoading)
            .accessibilityLabel(hasPhoto ? "Change group photo" : "Add group photo")

            if hasPhoto {
                Button("Remove photo", role: .destructive, action: onRemove)
                    .font(.caption.weight(.semibold))
                    .disabled(isLoading)
            } else {
                Text("Add group photo")
                    .font(.caption)
                    .foregroundStyle(Color.svSecondary)
            }

            if let error {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
        }
        .onChange(of: item) { _, newItem in
            guard let newItem else { return }
            onPick(newItem)
            item = nil
        }
    }
}
