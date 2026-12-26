//
//  StudySession.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Study sessions in group chats: a group admin or tutor starts one, every
//  member is notified, and members can ask questions that get marked
//  answered. When it ends, the chat shows a summary (and an optional AI summary).
//
//  Firestore
//    chats/{chatId}.studySession           -> StudySession while a session is live
//    chats/{chatId}/messages/{id}.sessionId -> the session a message was sent in
//    chats/{chatId}/messages/{id}.isQuestion / .answered
//    chats/{chatId}/messages/{id}.kind      -> "sessionStarted" / "sessionEnded"
//    chats/{chatId}/messages/{id}.summary   -> SessionSummary (on the "ended" message)
//

import Foundation

/// The live session, saved on the chat.
struct StudySession: Codable, Equatable {
    var id: String
    var topic: String
    var startedBy: String
    var startedAt: Date
}

/// A line the app adds to the chat (not typed by anyone).
enum ChatEventKind: String, Codable {
    case sessionStarted, sessionEnded
}

/// Shown when a session ends.
struct SessionSummary: Codable, Equatable {
    var sessionId: String
    var topic: String
    var minutes: Int
    var messageCount: Int
    var questionCount: Int
    var unansweredQuestions: [String]       // up to 5, so the group can follow up
    var aiSummary: [SummarySection]? = nil  // added later with "Create AI summary"
}

extension ChatModel {
    var isSessionLive: Bool { studySession != nil }
}

extension MessageModel {
    var isEvent: Bool { kind != nil }
    var isOpenQuestion: Bool { (isQuestion ?? false) && !(answered ?? false) }
}
