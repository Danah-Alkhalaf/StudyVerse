//
//  StudentChannelViewModel.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  The student's side: the channels they joined (grouped by course) and
//  joining a new one with a join code.
//

import Foundation
import Observation
import FirebaseFirestore

/// A course on the student's Courses tab, with the channels they joined in it.
struct CourseGroup: Identifiable, Equatable {
    let id: String
    let name: String
    let code: String
    var channels: [ChannelModel]

    var title: String { code.isEmpty ? name : "\(code) · \(name)" }
}

@MainActor
@Observable
final class StudentChannelViewModel {
    let student: UserModel

    var channels: [ChannelModel] = []
    var isLoading = true
    var banner: FeedbackMessage?

    // Join flow
    var code = ""
    var preview: JoinCodeRecord?
    var isWorking = false
    var codeError: String?
    var didJoin = false

    @ObservationIgnored private var listener: ListenerRegistration?

    init(student: UserModel) {
        self.student = student
    }

    // MARK: - Listening

    func startListening() {
        guard listener == nil, let uid = student.id else { isLoading = false; return }
        listener = ChannelService.shared.listenToChannels(ofStudent: uid) { [weak self] channels in
            self?.channels = channels.filter { !$0.isArchived }    // archived channels are hidden from students
            self?.isLoading = false
        } onError: { [weak self] error in
            self?.isLoading = false
            self?.banner = .error("Couldn't load your courses", error.localizedDescription)
        }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    /// Courses made from the joined channels, A to Z.
    var courseGroups: [CourseGroup] {
        let grouped = Dictionary(grouping: channels, by: \.courseId)
        return grouped.compactMap { courseId, items -> CourseGroup? in
            guard let first = items.first else { return nil }
            return CourseGroup(id: courseId, name: first.courseName, code: first.courseCode,
                               channels: items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending })
        }
        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    // MARK: - Join

    func codeChanged() {
        codeError = nil
        preview = nil
    }

    func lookUp() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            preview = try await ChannelService.shared.lookUp(joinCode: code)
            codeError = nil
        } catch {
            preview = nil
            codeError = error.localizedDescription
        }
    }

    func confirmJoin() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            let record = try await ChannelService.shared.join(code: code, student: student)
            banner = .success("You joined \(record.channelName)", record.courseName)
            didJoin = true
        } catch {
            codeError = error.localizedDescription
        }
    }

    func resetJoin() {
        code = ""; preview = nil; codeError = nil; didJoin = false
    }
}
