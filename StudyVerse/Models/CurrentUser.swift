//
//  CurrentUser.swift
//  StudyVerse
//
//  Created by Malak Husain on 01/12/2026.
//

import Foundation
import FirebaseAuth

enum CurrentUser {
    static var id: String {
        Auth.auth().currentUser?.uid ?? "user1"
    }
}
