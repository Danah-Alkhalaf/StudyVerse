//
//  RootView.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf (integration)
//
//  The first screen of the app. It joins everyone's work together:
//
//    not logged in  ->  WelcomeView   (Maira: log in / sign up / tutor verification)
//    logged in      ->  MainTabView   (Fatima's tabs, Dana's Courses, Malak's Chats)
//    admin          ->  AdminTabView  (Amnah: admin dashboard)
//
//  The logged-in user is passed down so each tab knows who they are and
//  whether they're a student or a tutor.
//

import SwiftUI

struct RootView: View {
    @State private var session = AppSession()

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
                } else {
                    MainTabView(
                        user: user,
                        onLoggedOut: { session.didLogOut() },
                        onPasswordChanged: { session.didLogOut(passwordChanged: true) })
                        .id(user.id)
                }
            }
        }
        .task { await session.restore() }
    }
}

#Preview { RootView() }
