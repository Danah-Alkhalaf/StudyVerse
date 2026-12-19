//
//  AdminService+Permissions.swift
//  StudyVerse
//
//  Admin permissions (AdminPermission in AdminModel.swift).
//
//  Firestore:
//    users/{uid}.adminPermissions   [String]  raw AdminPermission values, sorted
//                                   missing  -> the admin has ALL permissions
//                                   (so existing admins keep their access)
//
//  Who is logged in: AdminStore builds the current admin from the users listener and
//  sets AdminService.currentAdmin. Until that has loaded, every check below fails.
//
//  Rules kept here (the same must be enforced by the Firestore rules):
//    - Each admin write checks its permission with requirePermission(_:).
//    - Changing another admin's permissions needs Manage Settings.
//    - An admin can't remove their own Manage Settings, so at least one admin always
//      keeps it (the one making the change).
//    - Changing an ADMIN account (role, status, deactivating) or making someone an admin
//      also needs Manage Settings, so Manage Users alone can't create or remove admins.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

extension AdminService {
    private var permissionsDB: Firestore { Firestore.firestore() }

    /// uid of the logged-in account (nil when signed out).
    var currentUID: String? { Auth.auth().currentUser?.uid }

    // MARK: - Checks

    /// Throws unless the logged-in admin has `permission`.
    func requirePermission(_ permission: AdminPermission) throws {
        guard currentUID != nil else { throw AdminServiceError.notLoggedIn }
        guard let admin = currentAdmin, admin.id == currentUID, admin.hasPermission(permission) else {
            throw AdminServiceError.missingPermission
        }
    }

    /// Changing an admin account, or giving someone the admin role, also needs Manage Settings.
    /// Reads the account's current role once.
    func requireSettingsForAdminAccount(_ uid: String, newRole: UserRole?) async throws {
        if newRole == .admin {
            try requirePermission(.manageSettings)
            return
        }
        let snapshot: DocumentSnapshot
        do {
            snapshot = try await permissionsDB.collection("users").document(uid).getDocument()
        } catch {
            throw permissionsError(error)
        }
        if (snapshot.data()?["role"] as? String) == UserRole.admin.rawValue {
            try requirePermission(.manageSettings)
        }
    }

    // MARK: - Writing

    /// Saves another admin's permissions (Admin Permissions screen).
    func setAdminPermissions(_ permissions: Set<AdminPermission>, forAdmin uid: String) async throws {
        try requirePermission(.manageSettings)
        if uid == currentUID, !permissions.contains(.manageSettings) {
            throw AdminServiceError.cannotRemoveOwnSettingsAccess
        }
        do {
            try await permissionsDB.collection("users").document(uid).updateData([
                "adminPermissions": permissions.map(\.rawValue).sorted()
            ])
        } catch {
            throw permissionsError(error)
        }
    }

    // MARK: - Helpers

    private func permissionsError(_ error: Error) -> AdminServiceError {
        let nsError = error as NSError
        guard nsError.domain == FirestoreErrorDomain else { return .unknown }
        if nsError.code == FirestoreErrorCode.unavailable.rawValue { return .network }
        if nsError.code == FirestoreErrorCode.permissionDenied.rawValue { return .permissionDenied }
        return .unknown
    }
}
