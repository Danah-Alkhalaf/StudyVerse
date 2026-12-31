//
//  GroupModel.swift
//  StudyVerse
//
//  Created by Noori on 22/11/2026.
//
//  Firestore layout
//    quizGroups/{groupId}                  -> GroupModel (groupId = id.uuidString)
//    quizGroups/{groupId}/results/{uid}    -> GroupPlayerResult (one per player)
//    quizGroups/{groupId}/live/{uid}       -> LivePlayerProgress (live mode only)
//

import Foundation

/// A group that students create or join to play a quiz together.
/// Saved in Firestore, so everyone in the lobby sees the same members and the host's Start.
struct GroupModel: Identifiable, Codable, Hashable {
    enum Status: String, Codable {
        case waiting   // in the lobby, people can still join
        case playing   // the host started the quiz
    }

    /// Live mode: where the shared game is right now.
    enum LivePhase: String, Codable {
        case answering   // everyone is on `liveQuestion`, the timer is running
        case reveal      // the right answer and the scores are showing
        case finished    // the last question is done
    }

    let id: UUID
    var name: String
    var hostID: String
    var hostName: String
    var inviteCode: String
    var quizID: UUID?
    /// A copy of the quiz, so players who don't have it in their own library can still play it.
    var quiz: QuizModel?
    /// Player user IDs, in the order they joined (the host is first).
    var memberIDs: [String]
    /// Player names, in the same order as `memberIDs`.
    var memberNames: [String]
    var maxMembers: Int
    var status: Status
    var startedAt: Date?
    var createdAt: Date
    /// Which round this is (Play again adds 1). nil in groups made before rounds existed = round 1.
    var round: Int?

    // MARK: Live mode (all nil = own pace, like before)
    /// true = everyone answers the same question at the same time.
    var isLive: Bool?
    /// Index of the question everyone is on.
    var liveQuestion: Int?
    var livePhase: LivePhase?
    /// When the current question's timer started (set by the host).
    var questionStartedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        hostID: String,
        hostName: String,
        inviteCode: String,
        quiz: QuizModel? = nil,
        memberIDs: [String] = [],
        memberNames: [String] = [],
        maxMembers: Int = 6,
        status: Status = .waiting,
        startedAt: Date? = nil,
        createdAt: Date = Date(),
        round: Int = 1,
        isLive: Bool = false
    ) {
        self.id = id
        self.name = name
        self.hostID = hostID
        self.hostName = hostName
        self.inviteCode = inviteCode
        self.quizID = quiz?.id
        self.quiz = quiz
        self.memberIDs = memberIDs
        self.memberNames = memberNames
        self.maxMembers = maxMembers
        self.status = status
        self.startedAt = startedAt
        self.createdAt = createdAt
        self.round = round
        self.isLive = isLive
    }

    var memberCount: Int { memberIDs.count }

    var isFull: Bool { memberCount >= maxMembers }

    var hasStarted: Bool { status == .playing }

    /// The round being played now (1, 2, 3…).
    var currentRound: Int { round ?? 1 }

    /// true = live mode (same question at the same time for everyone).
    var liveMode: Bool { isLive ?? false }

    /// When the current live question's time runs out.
    var liveQuestionEndsAt: Date? {
        guard let questionStartedAt, let seconds = quiz?.secondsPerQuestion else { return nil }
        return questionStartedAt.addingTimeInterval(TimeInterval(seconds))
    }

    func isHost(_ userID: String) -> Bool { hostID == userID }

    func contains(_ userID: String) -> Bool { memberIDs.contains(userID) }

    /// The name saved for this player, if they're in the group.
    func name(of userID: String) -> String? {
        guard let index = memberIDs.firstIndex(of: userID),
              memberNames.indices.contains(index) else { return nil }
        return memberNames[index]
    }

    /// Every player as (id, name), in join order.
    var members: [(id: String, name: String)] {
        zip(memberIDs, memberNames).map { (id: $0, name: $1) }
    }

    /// First letters of the first two words, e.g. "Bio Night Cram" → "BN".
    var initials: String {
        PersonName.withoutTitle(name).split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()
    }
}

/// One player's finished quiz in a group (for the live ranking).
struct GroupPlayerResult: Identifiable, Codable, Hashable {
    var id: String { playerID }

    let playerID: String
    let playerName: String
    let result: QuizResultModel
    /// Which round this result is from. nil in older results = round 1.
    var round: Int?

    var roundNumber: Int { round ?? 1 }
}

/// Live mode: one player's progress in the current round, so everyone can see
/// "2 of 3 answered" and the scores between questions.
struct LivePlayerProgress: Identifiable, Codable, Hashable {
    var id: String { playerID }

    let playerID: String
    let playerName: String
    let round: Int
    /// Index of the last question they locked an answer for (-1 = none yet).
    var answeredQuestion: Int
    /// Their points so far.
    var points: Int
    /// Whether their answer to `answeredQuestion` was right.
    var lastCorrect: Bool
}

// MARK: - Sample data (previews only)
extension GroupModel {
    static let samples: [GroupModel] = [
        GroupModel(name: "Joins Practice", hostID: "u-ahmed", hostName: "Ahmed", inviteCode: "ABC123",
                   quiz: QuizModel.sample,
                   memberIDs: ["u-ahmed", "u-lina", "preview-user"],
                   memberNames: ["Ahmed", "Lina", "Noor"]),
        GroupModel(name: "Bio Night Cram", hostID: "preview-user", hostName: "Noor", inviteCode: "BIO456",
                   quiz: QuizModel.sample,
                   memberIDs: ["preview-user", "u-sara", "u-fatima"],
                   memberNames: ["Noor", "Sara", "Fatima"]),
        GroupModel(name: "Calc Crew", hostID: "u-omar", hostName: "Omar", inviteCode: "CAL789",
                   quiz: QuizModel.sample,
                   memberIDs: ["u-omar", "preview-user"],
                   memberNames: ["Omar", "Noor"],
                   status: .playing)
    ]
}
