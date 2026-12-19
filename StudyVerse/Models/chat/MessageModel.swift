//
//  MessageModel.swift
//  StudyVerse
//
//  Created by Malak Husain on 25/11/2026.
//

import Foundation
import FirebaseFirestore
import Combine

struct MessageModel: Identifiable, Codable {
    @DocumentID var id: String?
    var senderId: String
    var text: String
    @ServerTimestamp var timestamp: Date?
    var attachmentURL: String?
    var attachment: ChatAttachment?     // photo or PDF (see ChatAttachment.swift)
    var sharedQuiz: SharedQuiz?         // practice quiz (see SharedQuiz.swift)
}
