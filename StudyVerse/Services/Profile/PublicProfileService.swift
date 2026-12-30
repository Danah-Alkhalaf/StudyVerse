//
//  PublicProfileService.swift
//  StudyVerse
//
//  Branch: User-Profile-View
//  Owner: Maira Zaman
//
//  Loads what UserProfileView shows about ANOTHER user:
//    users/{uid}                   -> full name, username, role, avatar, institution
//    users/{uid}/progress/summary  -> Fatima's ProgressModel (level, XP, streak, stats)
//  Only the public fields are decoded (PublicUserFields has no email), so the
//  email is never stored or shown anywhere in the app.
//

import Foundation
import FirebaseFirestore

// MARK: - What a public profile shows

struct PublicProfile: Equatable, Identifiable {
    let id: String                     // Firebase Auth uid
    var fullName: String
    var username: String
    var role: UserRole
    var institution: String
    var avatar: AvatarConfig           // the active look
    var pet: PetConfig? = nil          // nil for students with no pet field yet
    var level: Int = 1
    var totalXP: Int = 0
    var streakDays: Int = 0
    var stats = StudyStats()           // Fatima's study counters (for badges)

    /// "Student · Bahrain Polytechnic", "Tutor · Bahrain Polytechnic".
    var roleLine: String {
        let role: String
        switch self.role {
        case .student: role = "Student"
        case .tutor:   role = "Tutor"
        case .admin:   role = "Admin"
        }
        return institution.isEmpty ? role : "\(role) · \(institution)"
    }
}

enum PublicProfileError: LocalizedError, Equatable {
    case notFound

    var errorDescription: String? {
        "This account doesn't exist or was removed."
    }
}

// MARK: - Service

@MainActor
final class PublicProfileService {
    static let shared = PublicProfileService()

    // Computed so previews never touch Firestore.
    private var db: Firestore { Firestore.firestore() }

    /// The public part of users/{uid}; the email is deliberately not here.
    private struct PublicUserFields: Decodable {
        var fullName: String
        var username: String
        var role: UserRole
        var avatar: AvatarConfig?
        var pet: PetConfig?
        var institution: String?
    }

    /// Throws PublicProfileError.notFound when users/{uid} doesn't exist,
    /// AuthError.network when offline.
    func fetchProfile(userId: String) async throws -> PublicProfile {
        let userRef = db.collection("users").document(userId)
        do {
            async let userSnapshot = userRef.getDocument()
            async let progressSnapshot = userRef.collection("progress").document("summary").getDocument()

            let userDoc = try await userSnapshot
            guard userDoc.exists else { throw PublicProfileError.notFound }
            let fields = try userDoc.data(as: PublicUserFields.self)

            // No progress document yet = a brand new account: all zeros.
            let progressDoc = try await progressSnapshot
            let progress = progressDoc.exists
                ? try progressDoc.data(as: ProgressModel.self)        // Fatima's model
                : ProgressModel.new(for: userId)

            return PublicProfile(id: userId,
                                 fullName: fields.fullName,
                                 username: fields.username,
                                 role: fields.role,
                                 institution: fields.institution ?? UserModel.defaultInstitution,
                                 avatar: fields.avatar ?? AvatarConfig(),
                                 pet: fields.pet,
                                 level: progress.xp.level,
                                 totalXP: progress.xp.totalXP,
                                 streakDays: progress.streak.current,
                                 stats: progress.stats)
        } catch let error as PublicProfileError {
            throw error
        } catch {
            throw Self.friendly(error)
        }
    }

    private static func friendly(_ error: Error) -> AuthError {
        let nsError = error as NSError
        if nsError.domain == FirestoreErrorDomain,
           nsError.code == FirestoreErrorCode.unavailable.rawValue {
            return .network
        }
        return AuthError.from(error)
    }
}

// MARK: - Sample data for SwiftUI previews

/// Sample looks for the profile previews: Vecteezy hair + Vecteezy outfits.
private extension AvatarConfig {
    static let sampleFemale = AvatarConfig(body: .female, skinTone: "light", hair: "vzBun",
                                           hairColor: "auburn", outfit: "vzTurtleneck", accessory: "none",
                                           outfitColor: "cream", earrings: "hoops")
    static let sampleMale = AvatarConfig(body: .male, skinTone: "brown", hair: "vzCurly",
                                         hairColor: "black", outfit: "vzSuit", accessory: "prescription02",
                                         outfitColor: "navy", facialHair: "beardLight")
}

extension PublicProfile {
    static let preview = PublicProfile(
        id: "preview-noor", fullName: "Noor Ahmed", username: "noor.codes", role: .student,
        institution: UserModel.defaultInstitution, avatar: .sampleFemale,
        level: 6, totalXP: 1_640, streakDays: 9,
        stats: StudyStats(quizzesCompleted: 14, perfectScores: 2, multiplayerWins: 5,
                          tasksCompleted: 22, materialsStudied: 11, totalStudyMinutes: 720))

    static let previewTutor = PublicProfile(
        id: "preview-tutor", fullName: "Yusuf Ali", username: "mr.yusuf", role: .tutor,
        institution: UserModel.defaultInstitution, avatar: .sampleMale,
        level: 2, totalXP: 150, streakDays: 1)

    static let previewNoAvatar = PublicProfile(
        id: "preview-new", fullName: "Sara Hasan", username: "sara_h", role: .student,
        institution: UserModel.defaultInstitution, avatar: AvatarConfig())
}
