//
//  CourseDetailView.swift
//  StudyVerse
//
//  Owner: Malak
//
//  One course: tutor, channel count, progress, the channels the student
//  joined, and (next) the lessons list from the design.
//

import SwiftUI

struct CourseDetailView: View {
    let course: CourseGroup
    let student: UserModel

    private var tutorNames: String {
        Set(course.channels.map(\.tutorName)).sorted().joined(separator: ", ")
    }

    private var subtitle: String {
        let count = course.channels.count
        let channels = "\(count) channel\(count == 1 ? "" : "s")"
        return tutorNames.isEmpty ? channels : "\(tutorNames) · \(channels)"
    }

    var body: some View {
        VStack(spacing: 0) {
            ChannelHeader(title: course.name)

            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.spacing) {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)

                    CourseProgressBar(value: 0)        // TODO: lesson progress (step 6)

                    SectionTitle(text: "Channels")
                        .padding(.top, 8)

                    ForEach(course.channels) { channel in
                        NavigationLink {
                            StudentChannelDashboardView(channel: channel, student: student)
                        } label: {
                            ChannelRow(channel: channel, showsTutor: true)
                        }
                        .buttonStyle(.plain)
                    }

                    SectionTitle(text: "Lessons")
                        .padding(.top, 8)

                    // Placeholder until the lessons list is built (step 5).
                    EmptyStateCard(systemImage: "doc.text", title: "Lessons coming soon",
                                   message: "Shared material and your own uploads will appear here.") {
                        EmptyView()
                    }
                }
                .padding(.horizontal, AppTheme.screenPadding)
                .padding(.vertical, AppTheme.spacing)
                .padding(.bottom, 90)
            }
        }
        .studyverseBackground()
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }
}
