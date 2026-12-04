//
//  ChatAttachment.swift
//  StudyVerse
//
//  Owner: Malak
//
//  A photo or PDF sent in a chat.
//
//  STORAGE IS TEMPORARY: for now the file is saved inside the message itself
//  (base64 in `data`), so it must be small: photos are shrunk to under 500 KB,
//  PDFs must be under 700 KB (a Firestore document holds at most 1 MB).
//  When real storage is chosen, write a new ChatAttachmentStore that uploads
//  the file and fills `url` instead, and change ChatAttachments.store.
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
        case .documentTooLarge: return "This PDF is too large to send for now (700 KB max)."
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

enum ChatAttachments {
    static let store: ChatAttachmentStore = InlineAttachmentStore()
    static let maxDocumentBytes = 700 * 1024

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

    /// The photo in a message (decoded once, then kept in memory).
    static func image(for attachment: ChatAttachment, key: String) -> UIImage? {
        if let cached = imageCache.object(forKey: key as NSString) { return cached }
        guard let data = attachment.fileData, let image = UIImage(data: data) else { return nil }
        imageCache.setObject(image, forKey: key as NSString)
        return image
    }
}
