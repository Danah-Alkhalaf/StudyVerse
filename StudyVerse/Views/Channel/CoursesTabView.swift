//
//  CoursesTabView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  What the Courses tab shows: the tutor's course/channel manager for
//  tutors, the joined-courses list for students.
//

import SwiftUI

struct CoursesTabView: View {
    let user: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    var body: some View {
        switch user.role {
        case .tutor:
            TutorCoursesView(tutor: user, onLoggedOut: onLoggedOut, onPasswordChanged: onPasswordChanged)
        case .student, .admin:
            // Malak: Courses | Group Quiz, own courses, lessons, upload (Views/Courses).
            StudentCoursesTab(student: user, onLoggedOut: onLoggedOut, onPasswordChanged: onPasswordChanged)
        }
    }
}
