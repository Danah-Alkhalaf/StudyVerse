//
//  ChatAttachment.swift
//  StudyVerse
//
//  Owner: Malak
//
//  A photo or PDF sent in a chat.
//
//  STORAGE:
//   - Cloudinary (when CloudinaryConfig is filled in): the file is uploaded and
//     the message keeps its link (`url`). PDFs up to 10 MB.
//   - Otherwise (fallback): the file is saved inside the message itself
//     (base64 in `data`), so PDFs must be under 700 KB (a Firestore document
//     holds at most 1 MB).
//  Photos are always shrunk to under 500 KB first.
//

import Foundation
import UIKit

enum ChatAttachmentKind: String, Codable {
    case photo, document
}

/// What is saved in the message (messages/{id}.attachment).
struct ChatAttachment: Codable, Equatable {
    var kind: ChatAttachmentKind
    var fileName: String
    var sizeBytes: Int
    var data: String?           // base64, temporary inline storage
    var url: String?            // for real storage later

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: Int64(sizeBytes), countStyle: .file)
    }

    /// Shown in the chat list ("📷 Photo", "📄 notes.pdf").
    var previewText: String {
        kind == .photo ? "📷 Photo" : "📄 \(fileName)"
    }

    var icon: String { kind == .photo ? "📷" : "📄" }

    var fileData: Data? {
        data.flatMap { Data(base64Encoded: $0) }
    }
}

/// A file picked in the chat but not sent yet.
struct PendingAttachment: Equatable {
    let kind: ChatAttachmentKind
    let fileName: String
    let data: Data
    let preview: UIImage?

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
    }
}

enum ChatAttachmentError: LocalizedError {
    case unreadable, notPDF, documentTooLarge

    var errorDescription: String? {
        switch self {
        case .unreadable:       return "Couldn't open that file. Try another one."
        case .notPDF:           return "Only PDF documents can be sent."
        case .documentTooLarge:
            let limit = ByteCountFormatter.string(fromByteCount: Int64(ChatAttachments.maxDocumentBytes), countStyle: .file)
            return "This PDF is too large to send (\(limit) max)."
        }
    }
}

// MARK: - Storage (swap this later)

protocol ChatAttachmentStore {
    func store(_ pending: PendingAttachment, chatId: String) async throws -> ChatAttachment
}

/// Temporary: keeps the file inside the message.
struct InlineAttachmentStore: ChatAttachmentStore {
    func store(_ pending: PendingAttachment, chatId: String) async throws -> ChatAttachment {
        ChatAttachment(kind: pending.kind,
                       fileName: pending.fileName,
                       sizeBytes: pending.data.count,
                       data: pending.data.base64EncodedString(),
                       url: nil)
    }
}

/// Uploads the file to Cloudinary (Dana's CloudinaryService) and keeps only its link.
struct CloudinaryAttachmentStore: ChatAttachmentStore {
    func store(_ pending: PendingAttachment, chatId: String) async throws -> ChatAttachment {
        let mimeType = pending.kind == .photo ? "image/jpeg" : "application/pdf"
        let result = try await CloudinaryService.shared.upload(data: pending.data,
                                                               fileName: pending.fileName,
                                                               mimeType: mimeType)
        return ChatAttachment(kind: pending.kind,
                              fileName: pending.fileName,
                              sizeBytes: pending.data.count,
                              data: nil,
                              url: result.url)
    }
}

enum ChatAttachments {
    /// Cloudinary when it's set up, otherwise the small inline fallback.
    static var store: ChatAttachmentStore {
        CloudinaryConfig.isConfigured ? CloudinaryAttachmentStore() : InlineAttachmentStore()
    }

    static var maxDocumentBytes: Int {
        CloudinaryConfig.isConfigured ? CloudinaryService.maxFileBytes : 700 * 1024
    }

    // MARK: Making attachments

    /// A photo from the library or camera, shrunk to under 500 KB (same as ProofFile).
    static func photo(from data: Data) async throws -> PendingAttachment {
        let jpeg = try await ProofFile.fromImage(data, fileName: "photo.jpg")
        return PendingAttachment(kind: .photo, fileName: "photo.jpg", data: jpeg.data, preview: UIImage(data: jpeg.data))
    }

    /// A PDF from the Files app: checked to be a real PDF and small enough.
    static func document(at url: URL) throws -> PendingAttachment {
        let canAccess = url.startAccessingSecurityScopedResource()
        defer { if canAccess { url.stopAccessingSecurityScopedResource() } }

        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size <= maxDocumentBytes else { throw ChatAttachmentError.documentTooLarge }
        guard let data = try? Data(contentsOf: url) else { throw ChatAttachmentError.unreadable }
        guard data.starts(with: Data("%PDF-".utf8)) else { throw ChatAttachmentError.notPDF }
        guard data.count <= maxDocumentBytes else { throw ChatAttachmentError.documentTooLarge }
        return PendingAttachment(kind: .document, fileName: url.lastPathComponent, data: data, preview: nil)
    }

    // MARK: Showing attachments

    private static let imageCache = NSCache<NSString, UIImage>()

    /// The photo in a message, if it's already available (inline or downloaded before).
    static func image(for attachment: ChatAttachment, key: String) -> UIImage? {
        if let cached = imageCache.object(forKey: key as NSString) { return cached }
        guard let data = attachment.fileData, let image = UIImage(data: data) else { return nil }
        imageCache.setObject(image, forKey: key as NSString)
        return image
    }

    /// Downloads an uploaded photo (Cloudinary link) once, then keeps it in memory.
    static func downloadImage(for attachment: ChatAttachment, key: String) async -> UIImage? {
        if let image = image(for: attachment, key: key) { return image }
        guard let data = await download(attachment.url), let image = UIImage(data: data) else { return nil }
        imageCache.setObject(image, forKey: key as NSString)
        return image
    }

    /// The file's bytes: inline, or downloaded from its link.
    static func fileData(for attachment: ChatAttachment) async -> Data? {
        if let data = attachment.fileData { return data }
        return await download(attachment.url)
    }

    /// Only a successful answer counts. Cloudinary answers 401 for PDFs until "Allow delivery
    /// of PDF and ZIP files" is on, and that error page must not be saved as the PDF.
    private static func download(_ link: String?) async -> Data? {
        guard let link, let url = URL(string: link),
              let (data, response) = try? await URLSession.shared.data(from: url) else { return nil }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            print("❌ Attachment download failed: server answered \(status)")
            return nil
        }
        return data
    }
}
