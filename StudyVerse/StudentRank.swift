//
//  StudentRank.swift
//  StudyVerse
//
//  Branch: feature/tutor-home
//  Owner: Fatima Hajeeh
//
//  One student on the tutor's leaderboard (leaderboard/{uid}).
//  Fields read: name, xp, weeklyXP, monthlyXP, level, streak.
//  `level` and `streak` are written by XPService; if an older document does not
//  have them yet, the level is worked out from the total XP and the streak is hidden.
//

import Foundation
import FirebaseFirestore
import Combine

struct StudentRank: Identifiable, Equatable {
    let id: String
    var name: String
    var xp: Int               // XP for the period being shown
    var level: Int
    var streak: Int?

    init(id: String, name: String, xp: Int, level: Int, streak: Int? = nil) {
        self.id = id
        self.name = name
        self.xp = xp
        self.level = level
        self.streak = streak
    }

    init?(document: QueryDocumentSnapshot, xpField: String) {
        guard let name = document["name"] as? String, !name.isEmpty else { return nil }
        let totalXP = document["xp"] as? Int ?? 0
        self.init(id: document.documentID,
                  name: name,
                  xp: document[xpField] as? Int ?? 0,
                  level: document["level"] as? Int ?? LevelCurve.level(forTotalXP: totalXP),
                  streak: document["streak"] as? Int)
    }

    /// "Level 8 · 14-day streak"
    var detailText: String {
        guard let streak else { return "Level \(level)" }
        return "Level \(level) · \(streak)-day streak"
    }
}

// MARK: - The tutor's own students

/// Students are the members of the channels this tutor created.
enum TutorStudents {
    static func channels(ofTutor uid: String) async throws -> [ChannelModel] {
        try await Firestore.firestore().collection("channels")
            .whereField("tutorId", isEqualTo: uid).getDocuments()
            .documents.compactMap { try? $0.data(as: ChannelModel.self) }
    }

    /// Leaderboard documents of these students (Firestore allows 30 ids per query).
    static func leaderboard(of ids: Set<String>) async throws -> [QueryDocumentSnapshot] {
        let all = Array(ids)
        var found: [QueryDocumentSnapshot] = []
        for start in stride(from: 0, to: all.count, by: 30) {
            let chunk = Array(all[start..<min(start + 30, all.count)])
            found += try await Firestore.firestore().collection("leaderboard")
                .whereField(FieldPath.documentID(), in: chunk).getDocuments().documents
        }
        return found
    }
}

// MARK: - Sample data (previews only)

extension StudentRank {
    static let samples: [StudentRank] = [
        .init(id: "1", name: "Sara Ali", xp: 2450, level: 8, streak: 14),
        .init(id: "2", name: "Omar Hassan", xp: 2310, level: 7, streak: 9),
        .init(id: "3", name: "Lina Saleh", xp: 2180, level: 7, streak: 7),
        .init(id: "4", name: "Noor Hasan", xp: 2050, level: 6, streak: 5),
        .init(id: "5", name: "Yusuf Karim", xp: 1940, level: 6, streak: 3),
        .init(id: "6", name: "Mariam Adel", xp: 1820, level: 5, streak: 4),
        .init(id: "7", name: "Hamza Ali", xp: 1700, level: 5, streak: 2),
        .init(id: "8", name: "Dana Faris", xp: 1590, level: 4, streak: 1)
    ]
}
