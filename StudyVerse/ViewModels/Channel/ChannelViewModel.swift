//
//  ChannelViewModel.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The tutor's side: lists their courses and channels in real time and
//  creates new channels (with a new or an existing course).
//

import Foundation
import Observation
import FirebaseFirestore

@MainActor
@Observable
final class ChannelViewModel {

    // MARK: Data
    var courses: [CourseModel] = []
    var channels: [ChannelModel] = []
    var isLoading = true
    var banner: FeedbackMessage?

    // MARK: Create-channel form
    static let newCourseTag = "__new__"
    var selectedCourseTag = ChannelViewModel.newCourseTag
    var newCourseName = ""
    var newCourseCode = ""
    var channelName = ""
    var channelDescription = ""
    var isCreating = false
    var showsErrors = false
    /// Set after a successful create, so the form can show the join code.
    var createdChannel: ChannelModel?

    let tutor: UserModel
    @ObservationIgnored private var courseListener: ListenerRegistration?
    @ObservationIgnored private var channelListener: ListenerRegistration?
    @ObservationIgnored private var createdCourse: CourseModel?

    init(tutor: UserModel) {
        self.tutor = tutor
    }

    // MARK: - Listening

    func startListening() {
        guard let uid = tutor.id else { isLoading = false; return }

        if courseListener == nil {
            courseListener = ChannelService.shared.listenToCourses(ofTutor: uid) { [weak self] courses in
                guard let self else { return }
                self.courses = courses.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                self.isLoading = false
            } onError: { [weak self] error in
                self?.isLoading = false
                self?.banner = .error("Couldn't load your courses", error.localizedDescription)
            }
        }
        if channelListener == nil {
            channelListener = ChannelService.shared.listenToChannels(ofTutor: uid) { [weak self] channels in
                self?.channels = channels.sorted {
                    ($0.createdAt ?? .distantFuture) > ($1.createdAt ?? .distantFuture)
                }
            } onError: { [weak self] error in
                self?.banner = .error("Couldn't load your channels", error.localizedDescription)
            }
        }
    }

    func stopListening() {
        courseListener?.remove(); courseListener = nil
        channelListener?.remove(); channelListener = nil
    }

    /// The course's channels, archived ones last.
    func channels(in course: CourseModel) -> [ChannelModel] {
        let items = channels.filter { $0.courseId == course.id }
        return items.filter { !$0.isArchived } + items.filter(\.isArchived)
    }

    // MARK: - Create channel

    var isNewCourse: Bool { selectedCourseTag == Self.newCourseTag }

    var channelNameError: String? {
        showsErrors && channelName.trimmingCharacters(in: .whitespaces).isEmpty ? "Enter a channel name." : nil
    }
    var courseNameError: String? {
        showsErrors && isNewCourse && newCourseName.trimmingCharacters(in: .whitespaces).isEmpty
            ? "Enter a course name." : nil
    }

    private var isFormValid: Bool {
        let channelOK = !channelName.trimmingCharacters(in: .whitespaces).isEmpty
        let courseOK = isNewCourse
            ? !newCourseName.trimmingCharacters(in: .whitespaces).isEmpty
            : courses.contains { $0.id == selectedCourseTag }
        return channelOK && courseOK
    }

    /// Pick a sensible starting course when the form opens.
    func prepareForm() {
        createdChannel = nil
        showsErrors = false
        if !isNewCourse, !courses.contains(where: { $0.id == selectedCourseTag }) {
            selectedCourseTag = Self.newCourseTag
        }
        if isNewCourse, newCourseName.isEmpty, let first = courses.first?.id {
            selectedCourseTag = first
        }
    }

    func resetForm() {
        newCourseName = ""; newCourseCode = ""
        channelName = ""; channelDescription = ""
        createdChannel = nil
        createdCourse = nil
        showsErrors = false
        selectedCourseTag = courses.first?.id ?? Self.newCourseTag
    }

    func createChannel() async {
        showsErrors = true
        guard isFormValid, !isCreating else { return }
        isCreating = true
        defer { isCreating = false }

        do {
            let course: CourseModel
            if isNewCourse {
                if let made = createdCourse {
                    course = made               // retry after the channel step failed
                } else {
                    course = try await ChannelService.shared.createCourse(
                        name: newCourseName, code: newCourseCode, description: "", tutor: tutor)
                    createdCourse = course
                }
            } else if let existing = courses.first(where: { $0.id == selectedCourseTag }) {
                course = existing
            } else {
                throw ChannelError.missingField("a course")
            }

            createdChannel = try await ChannelService.shared.createChannel(
                name: channelName, description: channelDescription, course: course, tutor: tutor)
            createdCourse = nil
        } catch {
            banner = .error("Couldn't create the channel", error.localizedDescription)
        }
    }
}
