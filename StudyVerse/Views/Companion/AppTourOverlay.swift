//
//  AppTourOverlay.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  A short tour led by the user's pet, shown the first time a student or
//  tutor opens the app on this phone (and again from the pet's ••• menu).
//  Each step switches to a tab, so the navbar's highlight moves to it while
//  the pet explains what the tab is for. The screen is dimmed but the navbar
//  stays bright, so the user sees which tab the pet is talking about.
//

import SwiftUI

/// One stop of the tour. `tab` is the index of the tab to open (nil = stay).
struct TourStep: Identifiable {
    let id = UUID()
    let tab: Int?
    let icon: String
    let title: String
    let message: String
    /// true when the step talks about the navbar (shows an arrow pointing down).
    var pointsAtNavbar = true
}

enum AppTour {
    static func steps(for role: UserRole, firstName: String, petName: String) -> [TourStep] {
        let welcome = TourStep(
            tab: 0, icon: "hand.wave.fill",
            title: "Hi \(firstName)!",
            message: "I'm \(petName), your StudyVerse companion. Let me show you around. It only takes a minute!",
            pointsAtNavbar: false)
        let companion = TourStep(
            tab: nil, icon: "pawprint.fill",
            title: "I'm always here",
            message: "Tap me in the corner any time. Ask me how something in the app works, or attach a PDF and ask me about it. I only answer about StudyVerse and your PDFs.",
            pointsAtNavbar: false)

        if role == .tutor {
            return [
                welcome,
                TourStep(tab: TutorTab.home.rawValue, icon: "house.fill", title: "Home",
                         message: "Your profile, notifications and the leaderboard of your students."),
                TourStep(tab: TutorTab.chats.rawValue, icon: "bubble.left.fill", title: "Chats",
                         message: "Message your students one to one or in groups."),
                TourStep(tab: TutorTab.channels.rawValue, icon: "person.2.fill", title: "Channels",
                         message: "Create a channel and share its code. Upload a PDF and I'll help AI turn it into notes, a summary, flashcards and a quiz."),
                TourStep(tab: TutorTab.channels.rawValue, icon: "paperplane.fill", title: "Review and assign",
                         message: "Edit anything the AI made, then Assign to Channel: choose what students see, when, and schedule the quiz.",
                         pointsAtNavbar: false),
                companion
            ]
        }
        return [
            welcome,
            TourStep(tab: StudyverseTab.home.rawValue, icon: "house.fill", title: "Home",
                     message: "Your level, XP, daily streak and coins, the leaderboard and today's tasks."),
            TourStep(tab: StudyverseTab.courses.rawValue, icon: "book.fill", title: "Courses",
                     message: "Add your own courses and upload PDFs to get notes, summaries, flashcards and practice quizzes. Group Quiz lets you play with friends."),
            TourStep(tab: StudyverseTab.chats.rawValue, icon: "bubble.left.fill", title: "Chats & Channels",
                     message: "Chat with classmates. Under Channels, join your tutor's channel with a code to get their materials and quizzes."),
            TourStep(tab: StudyverseTab.plan.rawValue, icon: "calendar.badge.checkmark", title: "Study Plan",
                     message: "Set a goal and a date. You'll get daily quests that give XP and keep your streak going."),
            companion
        ]
    }
}

struct AppTourOverlay: View {
    let companion: CompanionViewModel
    /// Opens a tab (index into the role's tabs).
    let selectTab: (Int) -> Void

    @State private var index = 0
    @State private var bounce = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var steps: [TourStep] {
        AppTour.steps(for: companion.user.role, firstName: companion.firstName, petName: companion.petName)
    }
    private var step: TourStep { steps[min(index, steps.count - 1)] }
    private var isLast: Bool { index >= steps.count - 1 }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.5)
                .ignoresSafeArea(edges: .top)
                .onTapGesture { next() }          // tapping anywhere moves on
                .accessibilityHidden(true)

            VStack(spacing: 0) {
                speechBubble
                    .id(index)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity))

                GeometryReader { proxy in
                    let arrowX = navbarItemCenter(width: proxy.size.width)
                    // The pet stands on the side away from the arrow.
                    let petOnLeft = arrowX.map { $0 > proxy.size.width / 2 } ?? true
                    ZStack(alignment: .bottomLeading) {
                        PetView(pet: companion.pet, size: 120)
                            .offset(y: bounce ? -6 : 0)
                            .position(x: petOnLeft ? AppTheme.screenPadding + 60 : proxy.size.width - AppTheme.screenPadding - 60,
                                      y: proxy.size.height - 60)
                            .accessibilityHidden(true)
                        if let arrowX {
                            Image(systemName: "arrow.down")
                                .font(.title.bold())
                                .foregroundStyle(.white)
                                .offset(y: bounce ? 4 : -4)
                                .position(x: arrowX, y: proxy.size.height - 20)
                                .accessibilityHidden(true)
                        }
                    }
                    .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.8), value: petOnLeft)
                    .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.8), value: arrowX)
                }
                .frame(height: 124)
            }
            .padding(.bottom, 4)
        }
        .onAppear {
            index = 0
            open(steps[0])
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { bounce = true }
        }
        .accessibilityAddTraits(.isModal)
    }

    private var speechBubble: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: step.icon)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(AppTheme.primary, in: Circle())
                Text(step.title)
                    .font(.title3.bold())
                    .foregroundStyle(AppTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(index + 1)/\(steps.count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Text(step.message)
                .font(.body)
                .foregroundStyle(AppTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                if !isLast {
                    Button("Skip tour") { finish() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                if index > 0 {
                    Button { back() } label: {
                        Text("Back")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppTheme.primary)
                            .padding(.horizontal, 16)
                            .frame(height: 40)
                            .background(AppTheme.cardInner, in: Capsule())
                    }
                }
                Button { next() } label: {
                    Text(isLast ? "Let's go!" : "Next")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .frame(height: 40)
                        .background(AppTheme.primary, in: Capsule())
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding(18)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .overlay(alignment: .bottomLeading) {
            // little tail pointing at the pet
            Image(systemName: "triangle.fill")
                .font(.system(size: 20))
                .foregroundStyle(AppTheme.surface)
                .rotationEffect(.degrees(180))
                .offset(x: 50, y: 14)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.bottom, 10)
        .accessibilityElement(children: .contain)
    }

    /// Where the step's tab sits in the navbar (same padding as FloatingTabBar / TutorFloatingTabBar).
    private func navbarItemCenter(width: CGFloat) -> CGFloat? {
        guard step.pointsAtNavbar, let tab = step.tab else { return nil }
        let count = CGFloat(companion.user.role == .tutor ? TutorTab.allCases.count : StudyverseTab.allCases.count)
        let inner = width - AppTheme.screenPadding * 2 - 12          // bar padding + capsule padding
        return AppTheme.screenPadding + 6 + inner / count * (CGFloat(tab) + 0.5)
    }

    // MARK: Moving through the steps

    private func next() {
        guard !isLast else { finish(); return }
        go(to: index + 1)
    }

    private func back() {
        guard index > 0 else { return }
        go(to: index - 1)
    }

    private func go(to newIndex: Int) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85)) {
            index = newIndex
        }
        open(steps[newIndex])
    }

    private func open(_ step: TourStep) {
        guard let tab = step.tab else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) { selectTab(tab) }
    }

    private func finish() {
        selectTab(0)
        withAnimation { companion.finishTour() }
    }
}
