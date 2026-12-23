//
//  TutorFloatingTabBar.swift
//  StudyVerse
//
//  Branch: feature/tutor-home
//  Owner: Fatima Hajeeh
//
//  Tutor navbar: Home, Chats, Channels (icons only, same floating pill as the
//  student navbar: 135° gradient, blur, white border, soft shadow, white
//  capsule on the active tab).
//

import SwiftUI

enum TutorTab: Int, CaseIterable, Identifiable {
    case home, chats, channels

    var id: Int { rawValue }

    var icon: String {
        switch self {
        case .home:     return "house"
        case .chats:    return "bubble.left"
        case .channels: return "person.2"
        }
    }

    var activeIcon: String {
        switch self {
        case .home:     return "house.fill"
        case .chats:    return "bubble.left.fill"
        case .channels: return "person.2.fill"
        }
    }

    /// Icons have no visible text, so VoiceOver needs these.
    var accessibilityName: String {
        switch self {
        case .home:     return "Home"
        case .chats:    return "Chats"
        case .channels: return "Channels"
        }
    }
}

struct TutorFloatingTabBar: View {
    @Binding var selection: TutorTab
    @Namespace private var capsuleNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(TutorTab.allCases) { tab in
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) {
                        selection = tab
                    }
                } label: {
                    ZStack {
                        if selection == tab {
                            Capsule()
                                .fill(AppTheme.surface.opacity(0.8))
                                .shadow(color: AppTheme.primary.opacity(0.15), radius: 6, y: 3)
                                .matchedGeometryEffect(id: "activeCapsule", in: capsuleNamespace)
                        }
                        Image(systemName: selection == tab ? tab.activeIcon : tab.icon)
                            .font(.title3)
                            .foregroundStyle(AppTheme.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: AppTheme.minTapSize + 12)                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.accessibilityName)
                .accessibilityAddTraits(selection == tab ? [.isSelected] : [])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(6)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule().fill(
                        LinearGradient(colors: [AppTheme.card.opacity(0.92), AppTheme.navEnd.opacity(0.80)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
                }
        }
        .overlay { Capsule().strokeBorder(AppTheme.surface.opacity(0.9), lineWidth: 1.5) }
        .shadow(color: AppTheme.primary.opacity(0.28), radius: 16, x: 0, y: 10)
        .frame(maxWidth: 520)                     // keeps the pill a sensible width on iPad
        .padding(.horizontal, AppTheme.screenPadding)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    struct Demo: View {
        @State var tab: TutorTab = .home
        var body: some View {
            Color.clear
                .studyverseBackground()
                .safeAreaInset(edge: .bottom) { TutorFloatingTabBar(selection: $tab) }
        }
    }
    return Demo()
}
