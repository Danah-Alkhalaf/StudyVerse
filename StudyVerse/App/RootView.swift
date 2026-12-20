//
//  RootView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf (integration)
//
//  The first screen of the app. It joins everyone's work together:
//
//    not logged in  ->  WelcomeView   (Maira: log in / sign up / tutor verification)
//    logged in      ->  TutorMainTabView for tutors (Home | Chats | Channels)
//                       MainTabView for students (Fatima's tabs, Dana's Courses, Malak's Chats)
//                       AdminTabView for admins (Amnah: admin dashboard)
//
//  The logged-in user is passed down so each tab knows who they are and
//  whether they're a student or a tutor.
//

import SwiftUI

struct RootView: View {
    @State private var session = AppSession()
    /// .task on a Group runs again each time the screen inside it changes,
    /// so this makes sure the saved login is only restored once.
    @State private var didRestore = false

    var body: some View {
        Group {
            switch session.state {
            case .loading:
                ProgressView()
                    .tint(AppTheme.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .studyverseBackground()

            case .loggedOut:
                WelcomeView(
                    startAt: session.passwordJustChanged ? [.login(passwordJustUpdated: true)] : [],
                    onLoggedIn: { session.didLogIn($0) })

            case .loggedIn(let user):
                if user.role == .admin {
                    // Admins go to Amnah's admin screens
                    AdminTabView(
                        adminName: user.fullName,
                        onLoggedOut: { session.didLogOut() })
                        .id(user.id)
                } else if user.role == .tutor {
                    // Tutors: Home | Chats | Channels (3 tabs)
                    TutorMainTabView(
                        user: user,
                        onLoggedOut: { session.didLogOut() },
                        onPasswordChanged: { session.didLogOut(passwordChanged: true) })
                        .id(user.id)
                } else {
                    // Students: Home | Courses | Chats | Plan (4 tabs)
                    MainTabView(
                        user: user,
                        onLoggedOut: { session.didLogOut() },
                        onPasswordChanged: { session.didLogOut(passwordChanged: true) })
                        .id(user.id)
                }
            }
        }
        .task {
            guard !didRestore else { return }
            didRestore = true
            await session.restore()
        }
    }
}

#Preview { RootView() }
