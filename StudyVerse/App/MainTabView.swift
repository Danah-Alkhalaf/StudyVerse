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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The logged-in user (passed down from RootView).
    let user: UserModel
    var onLoggedOut: () -> Void = {}
    var onPasswordChanged: () -> Void = {}

    var body: some View {
        // All tabs stay alive, so switching keeps scroll position and data (no flash of zeros).
        ZStack {
            tab(.home) { StudentHomeView(viewModel: homeViewModel, onOpenPlan: { selection = .plan },
                                            onLoggedOut: onLoggedOut, onPasswordChanged: onPasswordChanged) }
            tab(.courses) { CoursesTabView(user: user, onLoggedOut: onLoggedOut,
                                           onPasswordChanged: onPasswordChanged) }
            tab(.chats) { CommunicationTab(user: user) }
            tab(.plan) { StudyPlanView() }
        }
        .preferredColorScheme(.light)       // the design is light only
        .environment(tabBarState)
        // Navbar floats above the content on every tab, except on screens that
        // hide it (e.g. inside a chat) and while the keyboard is open.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsTabBar {
                FloatingTabBar(selection: $selection)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: showsTabBar)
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
private struct CommunicationTab: View {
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

    private var communicationPicker: some View {
        HStack(spacing: 6) {
            ForEach(CommunicationSection.allCases) { section in
                let isSelected = selectedSection == section

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedSection = section
                    }
                } label: {
                    Text(section.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(isSelected ? AppTheme.primary : Color.clear)
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(5)
        .background {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(Color.white.opacity(0.82))
                .overlay {
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .stroke(AppTheme.primary.opacity(0.10), lineWidth: 1)
                }
        }
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.top, 10)
        .padding(.bottom, 16)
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
            .background(Color.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
    case channels
    case chats

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// Student's joined channels, embedded in the Communication navigation stack.
private struct StudentCommunicationChannelsView: View {
    let student: UserModel
    @State private var viewModel: StudentChannelViewModel

    init(student: UserModel) {
        self.student = student
        _viewModel = State(initialValue: StudentChannelViewModel(student: student))
    }

    var body: some View {
        Group {
            if viewModel.isLoading {
                Spacer()
                ProgressView().tint(AppTheme.primary)
                Spacer()
            } else if viewModel.courseGroups.isEmpty {
                Spacer()
                EmptyStateCard(
                    systemImage: "bubble.left.and.bubble.right",
                    title: "No channels yet",
                    message: "Join a channel using the code shared by your tutor."
                )
                .padding(.horizontal, AppTheme.screenPadding)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        ForEach(viewModel.courseGroups) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                SectionTitle(text: group.title)

                                ForEach(group.channels) { channel in
                                    NavigationLink {
                                        StudentChannelDashboardView(channel: channel, student: student)
                                    } label: {
                                        ChannelRow(channel: channel, showsTutor: true)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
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
