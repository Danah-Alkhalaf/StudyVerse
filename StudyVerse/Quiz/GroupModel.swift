//
//  GroupModel.swift
//  QuizTest
//
//  Created by Noori on 22/11/2026.
//

import Foundation

/// A group that students create or join to play a quiz together.
struct GroupModel: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var hostName: String
    var inviteCode: String
    var quizID: UUID?
    var memberNames: [String]
    var maxMembers: Int

    init(
        id: UUID = UUID(),
        name: String,
        hostName: String,
        inviteCode: String,
        quizID: UUID? = nil,
        memberNames: [String] = [],
        maxMembers: Int = 6
    ) {
        self.id = id
        self.name = name
        self.hostName = hostName
        self.inviteCode = inviteCode
        self.quizID = quizID
        self.memberNames = memberNames
        self.maxMembers = maxMembers
    }

    var memberCount: Int { memberNames.count }

    var isFull: Bool { memberCount >= maxMembers }

    /// First letters of the first two words, e.g. "Bio Night Cram" → "BN".
    var initials: String {
        name.split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
    }
}

// MARK: - Sample data
extension GroupModel {
    static let samples: [GroupModel] = [
        GroupModel(name: "Joins Practice", hostName: "Ahmed", inviteCode: "ABC123",
                   memberNames: ["Ahmed", "Lina", "Omar"]),
        GroupModel(name: "Bio Night Cram", hostName: "Lina", inviteCode: "BIO456",
                   memberNames: ["Lina", "Sara", "Fatima", "Omar", "Ali"]),
        GroupModel(name: "Calc Crew", hostName: "Omar", inviteCode: "CAL789",
                   memberNames: ["Omar", "Noor"])
    ]
}
