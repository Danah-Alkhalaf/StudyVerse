//
//  TutorLeaderboardView.swift
//  StudyVerse
//
//  Branch: feature/tutor-leaderboard
//  Owner: Fatima Hajeeh
//
//  Matches Figma "Students Leaderboard": Weekly / Monthly / All Time, class
//  filter + student count, a podium for the top 3 and a list from rank 4.
//  Includes loading, empty and error states.
//

import SwiftUI

struct TutorLeaderboardView: View {
    @StateObject private var viewModel: TutorLeaderboardViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: TutorLeaderboardViewModel? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel ?? TutorLeaderboardViewModel())
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Students Leaderboard", showsBack: true, onBack: { dismiss() })

            TutorPeriodPicker(selection: $viewModel.period)
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, 8)

            classRow
                .padding(.horizontal, AppTheme.screenPadding)

            switch viewModel.state {
            case .loading:
                Spacer(); ProgressView("Loading rankings…").tint(AppTheme.primary); Spacer()

            case .empty:
                Spacer()
                EmptyStateCard(systemImage: "trophy", title: "No rankings yet",
                               message: "Students appear here once they earn XP.")
                    .padding(.horizontal, AppTheme.screenPadding)
                Spacer()

            case .failed(let message):
                Spacer()
                EmptyStateCard(systemImage: "wifi.exclamationmark", title: "Something went wrong",
                               message: message) {
                    Button("Try Again") { Task { await viewModel.load() } }
                        .buttonStyle(PrimaryButtonStyle())
                }
                .padding(.horizontal, AppTheme.screenPadding)
                Spacer()

            case .loaded:
                ScrollView {
                    VStack(spacing: 16) {
                        TutorPodium(students: viewModel.podium)
                        if !viewModel.rest.isEmpty { rankedList }
                    }
                    .padding(.horizontal, AppTheme.screenPadding)
                    .padding(.top, 8)
                    .padding(.bottom, 88)                // so the last item scrolls clear of the pet button
                    .frame(maxWidth: 700)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
        .studyverseBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.load() }
    }

    // MARK: Class filter + count

    private var classRow: some View {
        HStack {
            Menu {
                ForEach(viewModel.classOptions, id: \.self) { option in
                    Button(option) { viewModel.selectedClass = option }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(viewModel.selectedClass).font(.subheadline.weight(.medium))
                    Image(systemName: "chevron.down").font(.caption.bold())
                }
                .foregroundStyle(AppTheme.primary)
                .padding(.horizontal, 14)
                .frame(minHeight: AppTheme.minTapSize)
                .background(AppTheme.surface.opacity(0.7), in: Capsule())
            }
            .accessibilityLabel("Class")
            .accessibilityValue(viewModel.selectedClass)

            Spacer()
            Text(viewModel.countText).font(.footnote).foregroundStyle(AppTheme.textSecondary)
        }
    }

    // MARK: Ranks 4 and below

    private var rankedList: some View {
        VStack(spacing: 0) {
            ForEach(Array(viewModel.rest.enumerated()), id: \.element.id) { index, student in
                StudentRankRow(rank: index + 4, student: student)
                if index < viewModel.rest.count - 1 { Divider().overlay(AppTheme.surface.opacity(0.7)) }
            }
        }
    }
}

// MARK: - Period picker (white capsule on the selected segment)

private struct TutorPeriodPicker: View {
    @Binding var selection: LeaderboardPeriod
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 0) {
            ForEach(LeaderboardPeriod.allCases) { period in
                Button { withAnimation(.snappy) { selection = period } } label: {
                    Text(period.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selection == period ? AppTheme.primary : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: AppTheme.minTapSize)
                        .background {
                            if selection == period {
                                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(AppTheme.surface)
                                    .matchedGeometryEffect(id: "pick", in: ns)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == period ? [.isSelected] : [])
            }
        }
        .padding(4)
        .background(AppTheme.surface.opacity(0.55), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Podium (on screen: 2nd, 1st with a crown, 3rd)

private struct TutorPodium: View {
    let students: [StudentRank]

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            slot(1, rank: 2, height: 70)
            slot(0, rank: 1, height: 100)
            slot(2, rank: 3, height: 54)
        }
        .padding(.top, 8)
    }

    /// A missing student leaves an empty slot, so the podium keeps its shape.
    @ViewBuilder
    private func slot(_ index: Int, rank: Int, height: CGFloat) -> some View {
        if students.indices.contains(index) {
            column(students[index], rank: rank, height: height)
        } else {
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
        }
    }

    private func blockColor(_ rank: Int) -> Color {
        switch rank {
        case 1:  return AppTheme.primary          // indigo
        case 2:  return AppTheme.navEnd           // light blue
        default: return AppTheme.card
        }
    }

    private func column(_ student: StudentRank, rank: Int, height: CGFloat) -> some View {
        VStack(spacing: 4) {
            if rank == 1 {
                Image(systemName: "crown.fill").font(.subheadline).foregroundStyle(AppTheme.coin)
            }
            SavedAvatarView(userID: student.id, size: rank == 1 ? 56 : 44) {
                Text(String(student.name.prefix(1)).uppercased())
                    .font(rank == 1 ? .title3.weight(.semibold) : .subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(width: rank == 1 ? 56 : 44, height: rank == 1 ? 56 : 44)
                    .background(AppTheme.avatarFill, in: Circle())
                    .accessibilityHidden(true)
            }
            Text(student.name).font(.caption.weight(.semibold)).lineLimit(1)
            Text("\(student.xp.formatted()) XP").font(.caption).foregroundStyle(AppTheme.textSecondary)

            Text("\(rank)")
                .font(rank == 1 ? .largeTitle.bold() : .title.bold())
                .foregroundStyle(rank == 1 ? Color.white : AppTheme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: height)
                .background(blockColor(rank), in: UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16))
                .padding(.top, 4)
        }
        .foregroundStyle(AppTheme.textPrimary)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Rank \(rank), \(student.name), \(student.xp) XP")
    }
}

#Preview {
    TutorLeaderboardView(viewModel: TutorLeaderboardViewModel(previewStudents: StudentRank.samples))
}
