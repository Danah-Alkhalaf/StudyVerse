//
//  MaterialModel.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  A file a tutor shares in a channel. The file itself lives on Cloudinary;
//  Firestore only keeps the link and some details.
//
//  Firestore path: channels/{channelId}/materials/{materialId}
//

import Foundation
import FirebaseFirestore
import Combine

enum MaterialKind: String, Codable {
    case pdf, image, document, other

    init(fileName: String) {
        switch (fileName as NSString).pathExtension.lowercased() {
        case "pdf":                                   self = .pdf
        case "png", "jpg", "jpeg", "heic", "gif":     self = .image
        case "doc", "docx", "ppt", "pptx", "xls", "xlsx", "txt", "rtf":
                                                      self = .document
        default:                                      self = .other
        }
    }

    var icon: String {
        switch self {
        case .pdf:      return "doc.richtext.fill"
        case .image:    return "photo.fill"
        case .document: return "doc.text.fill"
        case .other:    return "doc.fill"
        }
    }

    var label: String {
        switch self {
        case .pdf:      return "PDF"
        case .image:    return "Image"
        case .document: return "Document"
        case .other:    return "File"
        }
    }
}

struct MaterialModel: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var title: String
    var fileName: String
    var fileURL: String                 // Cloudinary secure_url
    var kind: MaterialKind
    var sizeBytes: Int
    var cloudinaryPublicId: String
    var cloudinaryResourceType: String
    var uploadedBy: String              // tutor uid
    var uploadedByName: String
    @ServerTimestamp var createdAt: Date?

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: Int64(sizeBytes), countStyle: .file)
    }

    static let preview = MaterialModel(id: "m1", title: "Week 3 – Linked Lists", fileName: "week3.pdf",
                                       fileURL: "https://example.com/week3.pdf", kind: .pdf,
                                       sizeBytes: 1_200_000, cloudinaryPublicId: "x",
                                       cloudinaryResourceType: "image", uploadedBy: "tutor-1",
                                       uploadedByName: "Dana Alkhalaf")
}
