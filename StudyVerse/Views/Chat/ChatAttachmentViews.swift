//
//  ChatAttachmentViews.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Everything you see for chat attachments:
//   - AttachmentPreviewBar: the picked file above the message box (with ✕)
//   - MessageAttachmentView: a photo or PDF inside a message bubble
//   - PhotoViewer: a photo full screen
//   - CameraPicker: the camera (real iPhone only; the Simulator has none)
//

import SwiftUI
import UIKit
import QuickLook

// MARK: - Before sending

struct AttachmentPreviewBar: View {
    let attachment: PendingAttachment
    var onRemove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if let image = attachment.preview {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                Image(systemName: "doc.richtext.fill")
                    .font(.title2)
                    .frame(width: 48, height: 48)
                    .background(Color.svTeal, in: RoundedRectangle(cornerRadius: 10))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(attachment.kind == .photo ? "Photo" : attachment.fileName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(attachment.sizeText)
                    .font(.caption)
                    .foregroundStyle(Color.svSecondary)
            }
            Spacer(minLength: 0)

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.svSecondary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove attachment")
        }
        .foregroundStyle(Color.svPurple)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.svTealLight, in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Inside a message

struct MessageAttachmentView: View {
    let attachment: ChatAttachment
    let messageId: String
    let isMine: Bool

    @State private var showsPhoto = false
    @State private var previewURL: URL?
    @State private var downloadedImage: UIImage?
    @State private var isDownloading = false
    @State private var downloadFailed = false

    var body: some View {
        switch attachment.kind {
        case .photo:
            if let image = downloadedImage ?? ChatAttachments.image(for: attachment, key: messageId) {
                Button { showsPhoto = true } label: {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 220, height: min(220 * image.size.height / max(image.size.width, 1), 280))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Photo")
                .accessibilityHint("Opens the photo full screen")
                .fullScreenCover(isPresented: $showsPhoto) {
                    PhotoViewer(image: image)
                }
            } else if attachment.url != nil && !downloadFailed {
                // Uploaded photo: download it once
                ProgressView()
                    .frame(width: 220, height: 160)
                    .task(id: messageId) {
                        downloadedImage = await ChatAttachments.downloadImage(for: attachment, key: messageId)
                        downloadFailed = downloadedImage == nil
                    }
            } else {
                unavailable
            }

        case .document:
            Button(action: openDocument) {
                HStack(spacing: 10) {
                    if isDownloading {
                        ProgressView()
                    } else {
                        Image(systemName: "doc.richtext.fill")
                            .font(.title2)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(attachment.fileName)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(downloadFailed ? "Couldn't open. Tap to try again." : "PDF · \(attachment.sizeText)")
                            .font(.caption)
                            .opacity(0.8)
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(isMine ? Color.white : Color.svPurple)
                .padding(10)
                .frame(width: 220, alignment: .leading)
                .background((isMine ? Color.white : Color.svPurple).opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("PDF, \(attachment.fileName), \(attachment.sizeText)")
            .accessibilityHint("Opens a preview")
            .quickLookPreview($previewURL)
        }
    }

    private var unavailable: some View {
        Label("Attachment unavailable", systemImage: "exclamationmark.triangle")
            .font(.caption)
            .foregroundStyle(isMine ? Color.white : Color.svSecondary)
    }

    /// Saves the PDF to a temporary file (downloading it first if it was uploaded)
    /// so Quick Look can show it.
    private func openDocument() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(messageId)-\(attachment.fileName)")
        if FileManager.default.fileExists(atPath: url.path) {
            previewURL = url
            return
        }
        Task {
            isDownloading = true
            downloadFailed = false
            defer { isDownloading = false }
            guard let data = await ChatAttachments.fileData(for: attachment),
                  (try? data.write(to: url)) != nil else {
                downloadFailed = true
                return
            }
            previewURL = url
        }
    }
}

// MARK: - Full-screen photo

struct PhotoViewer: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Photo")
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .padding()
            .accessibilityLabel("Close")
        }
    }
}

// MARK: - Camera

struct CameraPicker: UIViewControllerRepresentable {
    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var onCapture: (UIImage) -> Void
    var onClose: () -> Void             // the screen showing the camera closes it

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onCapture(image) }
            parent.onClose()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onClose()
        }
    }
}
