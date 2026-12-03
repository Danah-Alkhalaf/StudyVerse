//
//  AddCourseViewModel.swift
//  StudyVerse
//
//  Owner: Malak
//
//  "Add course" (the + on the Courses tab). Two ways in, as in the
//  feature list:
//   1. Join code: the 6-character code the tutor shared
//   2. Browse: pick a course from the list
//  Both open a preview sheet; confirming joins a channel of that course.
//

import Foundation
import Observation

/// One channel the student can join from the preview sheet.
struct ChannelOption: Identifiable, Equatable {
    let id: String               // channelId
    let name: String
    let joinCode: String
    let studentCount: Int?       // nil when we only know the code
    let isJoined: Bool
}

/// What the preview sheet shows before the student confirms.
struct CoursePreview: Identifiable, Equatable {
    let id = UUID()
    let courseName: String
    let courseCode: String
    let tutorName: String
    let description: String
    let channels: [ChannelOption]

    var title: String { courseCode.isEmpty ? courseName : "\(courseCode) · \(courseName)" }
}

@MainActor
@Observable
final class AddCourseViewModel {
    enum Mode: String, CaseIterable, Hashable {
        case code = "Join code"
        case browse = "Browse"
    }

    let student: UserModel
    let joinedChannelIds: Set<String>

    var mode: Mode = .code

    // Join code
    var code = ""
    var codeError: String?

    // Browse
    var courses: [CourseModel] = []
    var searchText = ""
    var isLoadingCourses = false
    var browseError: String?

    // Preview sheet
    var preview: CoursePreview?
    var isWorking = false
    var joinError: String?

    // Result
    var joinedMessage: FeedbackMessage?
    var didJoin = false

    init(student: UserModel, joinedChannelIds: Set<String>) {
        self.student = student
        self.joinedChannelIds = joinedChannelIds
    }

    // MARK: - Join code

    func codeChanged() {
        codeError = nil
    }

    func lookUpCode() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        let normalized = ChannelService.normalize(code: code)
        do {
            let record = try await ChannelService.shared.lookUp(joinCode: normalized)
            codeError = nil
            joinError = nil
            preview = CoursePreview(
                courseName: record.courseName,
                courseCode: "",
                tutorName: record.tutorName,
                description: "",
                channels: [ChannelOption(id: record.channelId,
                                         name: record.channelName,
                                         joinCode: normalized,
                                         studentCount: nil,
                                         isJoined: joinedChannelIds.contains(record.channelId))])
        } catch {
            codeError = error.localizedDescription
        }
    }

    // MARK: - Browse

    var filteredCourses: [CourseModel] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return courses }
        return courses.filter {
            $0.name.localizedCaseInsensitiveContains(query)
            || $0.code.localizedCaseInsensitiveContains(query)
            || $0.tutorName.localizedCaseInsensitiveContains(query)
        }
    }

    func loadCoursesIfNeeded() async {
        guard courses.isEmpty, !isLoadingCourses else { return }
        await loadCourses()
    }

    func loadCourses() async {
        isLoadingCourses = true
        defer { isLoadingCourses = false }
        do {
            courses = try await CourseCatalogService.shared.allCourses()
            browseError = nil
        } catch {
            browseError = error.localizedDescription
        }
    }

    func openPreview(for course: CourseModel) async {
        guard let courseId = course.id, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            let channels = try await CourseCatalogService.shared.channels(inCourse: courseId)
            joinError = nil
            preview = CoursePreview(
                courseName: course.name,
                courseCode: course.code,
                tutorName: course.tutorName,
                description: course.description,
                channels: channels.compactMap { channel in
                    guard let channelId = channel.id else { return nil }
                    return ChannelOption(id: channelId,
                                         name: channel.name,
                                         joinCode: channel.joinCode,
                                         studentCount: channel.memberCount,
                                         isJoined: joinedChannelIds.contains(channelId))
                })
        } catch {
            browseError = error.localizedDescription
        }
    }

    // MARK: - Confirm

    func join(_ option: ChannelOption) async {
        guard !isWorking, !option.isJoined else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            let record = try await ChannelService.shared.join(code: option.joinCode, student: student)
            joinedMessage = .success("You joined \(record.courseName)", record.channelName)
            didJoin = true
        } catch {
            joinError = error.localizedDescription
        }
    }
}
