//
//  AdminStore+Users.swift
//  StudyVerse
//
//  "Add User" for the admin store.
//

import Foundation

extension AdminStore {
    /// Creates a new account. Returns nil on success, or the message to show.
    func addUser(name: String, email: String, role: ManagedUser.Role, status: ManagedUser.Status) async -> String? {
        let userRole = role.userRole
        let accountStatus: AccountStatus
        switch status {
        case .active:   accountStatus = userRole == .tutor ? .approved : .active
        case .inactive: accountStatus = .suspended
        }
        do {
            try await AdminService.shared.createUser(fullName: name, email: email,
                                                     role: userRole, status: accountStatus)
            return nil
        } catch {
            return (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Please try again."
        }
    }
}
