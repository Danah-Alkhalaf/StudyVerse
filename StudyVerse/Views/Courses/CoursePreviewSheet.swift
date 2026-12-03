//
//  CoursePreviewSheet.swift
//  StudyVerse
//
//  Owner: Malak
//
//  "Confirm the course in the preview sheet": shows the course, its tutor
//  and its channels. The student joins one channel to add the course.
//

import SwiftUI

struct CoursePreviewSheet: View {
    @Bindable var viewModel: AddCourseViewModel
    let preview: CoursePreview
    @Environment(\.dismiss) private var dismiss

    private var singleChannel: ChannelOption? {
        preview.channels.count == 1 ? preview.channels.first : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.spacing) {
                courseInfo

                if preview.channels.isEmpty {
                    Label("This course has no channels yet, so it can't be joined.",
                          systemImage: "info.circle")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                } else if let channel = singleChannel {
                    channelRow(channel, showsButton: false)
                    if channel.isJoined {
                        alreadyJoinedNote
                    } else {
                        PrimaryButton(title: "Join Course", isLoading: viewModel.isWorking) {
                            Task { await viewModel.join(channel) }
                        }
                    }
                } else {
                    Text("Choose a channel")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                    ForEach(preview.channels) { channel in
                        channelRow(channel, showsButton: true)
                    }
                }

                if let error = viewModel.joinError {
                    Label(error, systemImage: "exclamationmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.error)
                }

                SecondaryButton(title: "Cancel", isOutline: true) { dismiss() }
            }
            .padding(AppTheme.screenPadding)
        }
        .background(AppTheme.backgroundBase)
    }

    private var courseInfo: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Add this course?")
                .font(.footnote.bold())
                .foregroundStyle(AppTheme.success)
            Text(preview.title)
                .font(.title3.bold())
                .foregroundStyle(AppTheme.textPrimary)
            Text("Tutor: \(preview.tutorName)")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
            if !preview.description.isEmpty {
                Text(preview.description)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                    .padding(.top, 4)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var alreadyJoinedNote: some View {
        Label("You're already in this course.", systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppTheme.success)
    }

    private func channelRow(_ channel: ChannelOption, showsButton: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "bubble.left.and.text.bubble.right.fill")
                .foregroundStyle(AppTheme.primary)
                .frame(width: 40, height: 40)
                .background(AppTheme.cardInner, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(channel.name)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                if let count = channel.studentCount {
                    Text("\(count) student\(count == 1 ? "" : "s")")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            Spacer(minLength: 0)

            if showsButton {
                if channel.isJoined {
                    Text("Joined")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.success)
                } else {
                    Button("Join") { Task { await viewModel.join(channel) } }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 36)
                        .background(AppTheme.primary, in: Capsule())
                        .disabled(viewModel.isWorking)
                        .accessibilityLabel("Join \(channel.name)")
                }
            }
        }
        .padding(12)
        .background(AppTheme.card.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
