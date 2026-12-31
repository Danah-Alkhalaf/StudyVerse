//
//  MainTabView.swift
//  StudyVerse
//
//  Branch: feature/student-home-ui
//  Owner: Fatima Hajeeh
//
//  Hosts the 4 tabs and the floating pill navbar.
//  Courses = Dana's channels (tutor or student view by role),
//  Chats = Malak's Communication screens.
//

import SwiftUI
import UIKit
import Combine

struct MainTabView: View {
    @State private var selection: StudyverseTab = .home
    @StateObject private var homeViewModel = StudentHomeViewModel()
    /// Screens can hide the navbar (see FloatingTabBarVisibility.swift). Malak
    @State private var tabBarState = FloatingTabBarState()
    @State private var isKeyboardVisible = false
    /// Level-up popup (Fatima).
    @State private var newLevel = 1
    @State private var showLevelUp = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The logged-in user (passed down from RootView).
    let user: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    /// The pet companion and the first-time tour (Dana).
    @State private var companion: CompanionViewModel

    init(user: UserModel, onLoggedOut: @escaping () -> Void = {}, onPasswordChanged: @escaping () -> Void = {}) {
        self.user = user
        self.onLoggedOut = onLoggedOut
        self.onPasswordChanged = onPasswordChanged
        _companion = State(initialValue: CompanionViewModel(user: user))
    }

    var body: some View {
        // All tabs stay alive, so switching keeps scroll position and data (no flash of zeros).
        ZStack {
            tab(.home) { StudentHomeView(viewModel: homeViewModel, onOpenPlan: { selection = .plan },
                                            onOpenChats: { selection = .chats },
                                            onLoggedOut: onLoggedOut, onPasswordChanged: onPasswordChanged) }
            tab(.courses) { CoursesTabView(user: user, onLoggedOut: onLoggedOut,
                                           onPasswordChanged: onPasswordChanged) }
            tab(.chats) { CommunicationTab(user: user) }
            tab(.plan) { StudyPlanView() }
        }
        // The pet floats just above the navbar; the tour dims everything but the navbar.
        .overlay(alignment: .bottomTrailing) {
            if showsTabBar && !companion.isTourShowing {
                CompanionButton(companion: companion)
                    .padding(.trailing, 16)
                    .padding(.bottom, 4)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .overlay {
            if companion.isTourShowing {
                AppTourOverlay(companion: companion) { index in
                    selection = StudyverseTab(rawValue: index) ?? .home
                }
                .transition(.opacity)
            }
        }
        .environment(tabBarState)
        .environment(companion)
        // Navbar floats above the content on every tab, except on screens that
        // hide it (e.g. inside a chat) and while the keyboard is open.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsTabBar {
                FloatingTabBar(selection: $selection)
                    .allowsHitTesting(!companion.isTourShowing)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: showsTabBar)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: companion.isTourShowing)
        .sheet(isPresented: $companion.isChatOpen) {
            CompanionChatView(companion: companion)
        }
        // Level-up popup (Fatima)
        .onReceive(NotificationCenter.default.publisher(for: .studentLeveledUp)) { note in
            newLevel = note.userInfo?["level"] as? Int ?? newLevel
            showLevelUp = true
        }
        .sheet(isPresented: $showLevelUp) { LevelUpView(level: newLevel) }
        .task {
            try? await Task.sleep(for: .seconds(0.8))   // let Home load first
            companion.showTourIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardVisible = false
        }
    }

    private var showsTabBar: Bool {
        !isKeyboardVisible && !tabBarState.isHidden(on: selection)
    }
}

/// Communication area. Students can switch between their joined channels and chats.
struct CommunicationTab: View {
    let user: UserModel

    @State private var selectedSection = CommunicationSection.chats

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScreenHeader(title: "Communication") {
                    if user.role == .student && selectedSection == .channels {
                        NavigationLink {
                            StudentCommunicationJoinDestination(student: user)
                        } label: {
                            HeaderCircleButtonLabel(systemImage: "plus", label: "Join a channel")
                        }
                        .accessibilityLabel("Join a channel")
                    } else if user.role == .student || user.role == .tutor || user.role == .admin {
                        NavigationLink {
                            NewMessageView()
                        } label: {
                            HeaderCircleButtonLabel(systemImage: "plus.bubble", label: "New message")
                        }
                        .accessibilityLabel("New message")
                    }
                }

                if user.role == .student {
                    communicationPicker
                }

                if user.role == .student && selectedSection == .channels {
                    StudentCommunicationChannelsView(student: user)
                } else {
                    ChatsListView()
                }
                Spacer(minLength: 0)
            }
            .studyverseBackground()
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// Same pill switch as the Courses tab (Courses | Group Quiz).
    private var communicationPicker: some View {
        PillSwitch(options: CommunicationSection.allCases, selection: $selectedSection) { $0.title }
            .padding(.horizontal, AppTheme.screenPadding)
            .padding(.bottom, 8)
    }
}

/// Keeps the header's icon button styling consistent with the other StudyVerse screens.
private struct HeaderCircleButtonLabel: View {
    let systemImage: String
    let label: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.headline)
            .foregroundStyle(AppTheme.primary)
            .frame(width: AppTheme.minTapSize, height: AppTheme.minTapSize)
            .background(AppTheme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .accessibilityLabel(label)
    }
}

/// NavigationLink destination wrapper so the join screen shares the channels view model.
private struct StudentCommunicationJoinDestination: View {
    @State private var viewModel: StudentChannelViewModel

    init(student: UserModel) {
        _viewModel = State(initialValue: StudentChannelViewModel(student: student))
    }

    var body: some View {
        JoinChannelView(viewModel: viewModel)
    }
}

private enum CommunicationSection: String, CaseIterable, Identifiable {
    case chats
    case channels

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// Student's joined channels, embedded in the Communication navigation stack.
/// Search by course, channel or tutor; each course is one rounded group of channels.
private struct StudentCommunicationChannelsView: View {
    let student: UserModel
    @State private var viewModel: StudentChannelViewModel
    @State private var search = ""

    init(student: UserModel) {
        self.student = student
        _viewModel = State(initialValue: StudentChannelViewModel(student: student))
    }

    /// A course matching the search keeps all its channels; otherwise only matching channels show.
    private var visibleGroups: [CourseGroup] {
        viewModel.courseGroups.compactMap { group in
            if channelSearchMatches(search, group.name, group.code) { return group }
            var filtered = group
            filtered.channels = group.channels.filter { channelSearchMatches(search, $0.name, $0.tutorName) }
            return filtered.channels.isEmpty ? nil : filtered
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.isLoading {
                Spacer()
                ProgressView().tint(AppTheme.primary)
                Spacer()
            } else if viewModel.courseGroups.isEmpty {
                Spacer()
                EmptyStateCard(
                    systemImage: "bubble.left.and.bubble.right",
                    title: "No channels yet",
                    message: "Tap + to join a channel with the code your tutor shared."
                )
                .padding(.horizontal, AppTheme.screenPadding)
                Spacer()
            } else {
                ChannelSearchField(placeholder: "Search courses, channels or tutors", text: $search)
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.bottom, 8)

                let groups = visibleGroups
                if groups.isEmpty {
                    ContentUnavailableView.search(text: search)
                        .frame(maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 24) {
                            ForEach(groups) { group in
                                ChannelGroupSection(name: group.name, code: group.code,
                                                    channels: group.channels) { channel in
                                    NavigationLink {
                                        StudentChannelDashboardView(channel: channel, student: student)
                                    } label: {
                                        ChannelRow(channel: channel, showsTutor: true, showsCourse: false)
                                    }
                                    .buttonStyle(ChannelRowButtonStyle())
                                }
                            }
                        }
                        .padding(.horizontal, AppTheme.screenPadding)
                        .padding(.top, 8)
                        .padding(.bottom, 96)       // room for the floating tab bar
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .feedbackBanner($viewModel.banner)
        .onAppear { viewModel.startListening() }
        .onDisappear { viewModel.stopListening() }
    }
}

private extension MainTabView {
    @ViewBuilder
    func tab<Content: View>(_ tab: StudyverseTab, @ViewBuilder content: () -> Content) -> some View {
        let isSelected = selection == tab
        content()
            .environment(\.floatingTabBarTab, tab)
            .opacity(isSelected ? 1 : 0)
            .allowsHitTesting(isSelected)
            .accessibilityHidden(!isSelected)
    }
}

#Preview { MainTabView(user: .preview) }
