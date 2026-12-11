//
//  MaterialModel.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Extracted PDF material. The original PDF is never uploaded or retained;
//  only its extracted text and metadata are stored in Firestore.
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
    var fileURL: String                 // Legacy field; new materials leave this empty.
    var extractedText: String?           // Extracted PDF text for future AI generation.
    var kind: MaterialKind
    var sizeBytes: Int
    var cloudinaryPublicId: String      // Legacy fields; empty for newly extracted PDFs.
    var cloudinaryResourceType: String
    var uploadedBy: String              // tutor uid
    var uploadedByName: String
    @ServerTimestamp var createdAt: Date?

    // MARK: AI-generated content (all optional so older materials still load)
    var pageCount: Int? = nil
    var notes: [NoteSection]? = nil
    var summary: [SummarySection]? = nil
    var flashcards: [Flashcard]? = nil
    /// The generated quiz before it is assigned. Assigning copies it into
    /// channels/{channelId}/quizzes/{quizId} as a QuizModel.
    var quizQuestions: [QuestionModel]? = nil
    var quizId: String? = nil
    /// What students can see. nil = an older material (its text is visible).
    var sharing: MaterialSharing? = nil
    /// Students only see the material from this date on.
    var visibleFrom: Date? = nil

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: Int64(sizeBytes), countStyle: .file)
    }

    static let preview = MaterialModel(id: "m1", title: "Week 3 – Linked Lists", fileName: "week3.pdf",
                                       fileURL: "https://example.com/week3.pdf", extractedText: nil, kind: .pdf,
                                       sizeBytes: 1_200_000, cloudinaryPublicId: "x",
                                       cloudinaryResourceType: "image", uploadedBy: "tutor-1",
                                       uploadedByName: "Dana Alkhalaf")
}
