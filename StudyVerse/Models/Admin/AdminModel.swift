//
//  AdminModel.swift
//  StudyVerse
//
//  Owner: Amnah Zuhair (Sprint 1: "Create AdminModel")
//
//  Admins are NOT a separate collection. An admin is a normal users/{uid}
//  document whose `role` is "admin" (see UserModel). This model is a typed
//  view of that document for the admin area.
//
//  Optional extra field on users/{uid}:
//      adminPermissions: [String]   // raw values of AdminPermission
//  If the field is missing, the admin has ALL permissions.
//  Optional: lastActiveAt (Timestamp), written by the admin area if wanted.
//

import Foundation
import FirebaseFirestore

// MARK: - Permissions

enum AdminPermission: String, Codable, CaseIterable, Identifiable, Hashable {
    case manageUsers
    case approveTutors
    case manageTickets
    case moderateContent
    case viewAnalytics
    case manageSettings

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .manageUsers:     return "Manage Users"
        case .approveTutors:   return "Approve Tutors"
        case .manageTickets:   return "Manage Tickets"
        case .moderateContent: return "Moderate Content"
        case .viewAnalytics:   return "View Analytics"
        case .manageSettings:  return "Manage Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .manageUsers:     return "person.2.fill"
        case .approveTutors:   return "checkmark.seal.fill"
        case .manageTickets:   return "ticket.fill"
        case .moderateContent: return "flag.fill"
        case .viewAnalytics:   return "chart.bar.fill"
        case .manageSettings:  return "gearshape.fill"
        }
    }
}

// MARK: - AdminModel

struct AdminModel: Identifiable, Codable, Equatable {
    @DocumentID var id: String?          // = Firebase Auth uid
    var fullName: String
    var username: String
    var email: String
    var avatar: AvatarConfig = AvatarConfig()
    var permissions: Set<AdminPermission> = Set(AdminPermission.allCases)
    var createdAt: Date?
    var lastActiveAt: Date?

    /// Admins always have this role.
    var role: UserRole { .admin }

    init(id: String? = nil,
         fullName: String,
         username: String,
         email: String,
         avatar: AvatarConfig = AvatarConfig(),
         permissions: Set<AdminPermission> = Set(AdminPermission.allCases),
         createdAt: Date? = nil,
         lastActiveAt: Date? = nil) {
        self.id = id
        self.fullName = fullName
        self.username = username
        self.email = email
        self.avatar = avatar
        self.permissions = permissions
        self.createdAt = createdAt
        self.lastActiveAt = lastActiveAt
    }

    /// Returns nil unless the user is an admin. UserModel has no
    /// `adminPermissions` field, so a user-based admin gets all permissions.
    init?(user: UserModel) {
        guard user.role == .admin else { return nil }
        self.init(id: user.id,
                  fullName: user.fullName,
                  username: user.username,
                  email: user.email,
                  avatar: user.avatar,
                  permissions: Set(AdminPermission.allCases),
                  createdAt: user.createdAt,
                  lastActiveAt: nil)
    }

    func hasPermission(_ permission: AdminPermission) -> Bool {
        permissions.contains(permission)
    }

    var initials: String {
        let parts = fullName.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map { String($0) }.joined()
        return letters.isEmpty ? "A" : letters.uppercased()
    }

    // MARK: Firestore

    enum CodingKeys: String, CodingKey {
        case id, fullName, username, email, avatar
        case adminPermissions
        case createdAt, lastActiveAt
    }

    /// Fields to merge into users/{uid} when changing permissions.
    var permissionsUpdate: [String: Any] {
        ["adminPermissions": permissions.map { $0.rawValue }.sorted()]
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        _id          = try c.decode(DocumentID<String>.self, forKey: .id)
        fullName     = try c.decodeIfPresent(String.self, forKey: .fullName) ?? ""
        username     = try c.decodeIfPresent(String.self, forKey: .username) ?? ""
        email        = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        avatar       = try c.decodeIfPresent(AvatarConfig.self, forKey: .avatar) ?? AvatarConfig()
        createdAt    = try c.decodeIfPresent(Date.self, forKey: .createdAt)
        lastActiveAt = try c.decodeIfPresent(Date.self, forKey: .lastActiveAt)
        if let raw = try c.decodeIfPresent([String].self, forKey: .adminPermissions) {
            permissions = Set(raw.compactMap { AdminPermission(rawValue: $0) })
        } else {
            permissions = Set(AdminPermission.allCases)
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fullName, forKey: .fullName)
        try c.encode(username, forKey: .username)
        try c.encode(email, forKey: .email)
        try c.encode(avatar, forKey: .avatar)
        try c.encode(permissions.map { $0.rawValue }.sorted(), forKey: .adminPermissions)
        try c.encodeIfPresent(createdAt, forKey: .createdAt)
        try c.encodeIfPresent(lastActiveAt, forKey: .lastActiveAt)
    }
}

// MARK: - Sample data for SwiftUI previews

extension AdminModel {
    static let sample = AdminModel(
        id: "preview-admin",
        fullName: "Amnah Zuhair",
        username: "amnah",
        email: "amnah@example.com",
        permissions: Set(AdminPermission.allCases),
        createdAt: Date(timeIntervalSinceNow: -60 * 60 * 24 * 90),
        lastActiveAt: Date()
    )
}
