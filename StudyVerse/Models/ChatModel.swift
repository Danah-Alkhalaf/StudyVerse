//
//  ChatModel.swift
//  StudyVerse
//
//  Created by Malak Husain on 25/11/2026.
//

import Foundation
import FirebaseFirestore

struct ChatModel: Identifiable, Codable {
    @DocumentID var id: String?
    var participants: [String]
    var isGroup: Bool
    var groupName: String?
    var lastMessage: String
    var lastMessageTime: Date?
    var unreadCounts: [String: Int]
}
