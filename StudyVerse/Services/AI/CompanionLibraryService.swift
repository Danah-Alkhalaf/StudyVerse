//
//  CompanionLibraryService.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Collects the materials the pet companion is allowed to answer from:
//
//    Students  • materials in the channels they joined (only ones the tutor
//                made visible), from channels/{id}/materials
//              • lessons in their own courses, from users/{uid}/lessons
//                (PDF text in users/{uid}/lessons/{id}/source/text)
//    Tutors    • materials in the channels they teach
//
//  One-time reads (no listeners), done when the pet first appears.
//

import Foundation
import FirebaseFirestore

/// One PDF the companion can answer about.
struct CompanionSource: Identifiable, Equatable {
    enum Kind { case channel, course }

    let id: String          // "channel:<channelId>:<materialId>" or "lesson:<lessonId>"
    let kind: Kind
    let title: String
    /// Where it comes from, e.g. "Ict · It 6023" (channel) or "Networks" (course).
    let group: String
    /// The whole PDF text (used when the user picks this one material).
    let text: String
    /// A short version: summary and notes, or the start of the text
    /// (used when the pet looks at all materials at once, so answers stay fast).
    let brief: String

    var material: CompanionMaterial { CompanionMaterial(title: title, text: text, group: group) }
    var briefMaterial: CompanionMaterial { CompanionMaterial(title: title, text: brief, group: group) }
}

@MainActor
final class CompanionLibraryService {
    static let shared = CompanionLibraryService()
    private let db = Firestore.firestore()
    private init() {}

    func load(for user: UserModel) async throws -> [CompanionSource] {
        guard let uid = user.id else { return [] }
        var sources = try await channelMaterials(for: user, uid: uid)
        if user.role == .student {
            sources += try await courseLessons(uid: uid)
        }
        return sources
    }

    // MARK: Channels

    private func channelMaterials(for user: UserModel, uid: String) async throws -> [CompanionSource] {
        let channelQuery: Query = user.role == .tutor
            ? db.collection("channels").whereField("tutorId", isEqualTo: uid)
            : db.collection("channels").whereField("memberIds", arrayContains: uid)

        let channels = try await channelQuery.getDocuments().documents
            .compactMap { try? $0.data(as: ChannelModel.self) }

        var sources: [CompanionSource] = []
        for channel in channels {
            guard let channelId = channel.id else { continue }
            if user.role == .student && channel.isArchived { continue }    // hidden from students
            // One channel that can't be read shouldn't hide the others.
            let documents = (try? await db.collection("channels").document(channelId)
                .collection("materials").getDocuments().documents) ?? []
            let materials = documents.compactMap { try? $0.data(as: MaterialModel.self) }

            for material in materials {
                guard let materialId = material.id else { continue }
                // Students only get what the tutor has made visible.
                if user.role == .student && !material.isVisibleToStudents() { continue }
                let text = Self.text(original: material.extractedText,
                                     notes: material.notes ?? [], summary: material.summary ?? [])
                guard !text.isEmpty else { continue }
                sources.append(CompanionSource(id: "channel:\(channelId):\(materialId)", kind: .channel,
                                               title: material.title,
                                               group: "\(channel.name) · \(channel.courseName)",
                                               text: text,
                                               brief: Self.brief(text: text, notes: material.notes ?? [],
                                                                 summary: material.summary ?? [])))
            }
        }
        return sources.sorted { $0.group == $1.group ? $0.title < $1.title : $0.group < $1.group }
    }

    // MARK: Student's own courses

    private func courseLessons(uid: String) async throws -> [CompanionSource] {
        let userRef = db.collection("users").document(uid)
        let courses = try await userRef.collection("courses").getDocuments().documents
            .compactMap { try? $0.data(as: StudyCourse.self) }
        let courseNames = Dictionary(uniqueKeysWithValues: courses.compactMap { course in
            course.id.map { ($0, course.name) }
        })

        let lessons = try await userRef.collection("lessons").getDocuments().documents
            .compactMap { try? $0.data(as: LessonModel.self) }

        var sources: [CompanionSource] = []
        for lesson in lessons {
            guard let lessonId = lesson.id else { continue }
            let original = try? await StudyCourseService.shared.sourceText(lessonId: lessonId, uid: uid)
            let text = Self.text(original: original, notes: lesson.notes, summary: lesson.summary)
            guard !text.isEmpty else { continue }
            sources.append(CompanionSource(id: "lesson:\(lessonId)", kind: .course,
                                           title: lesson.title,
                                           group: courseNames[lesson.courseId] ?? "My courses",
                                           text: text,
                                           brief: Self.brief(text: text, notes: lesson.notes,
                                                             summary: lesson.summary)))
        }
        return sources.sorted { $0.group == $1.group ? $0.title < $1.title : $0.group < $1.group }
    }

    // MARK: Text

    /// Summary + notes when they exist (they already cover the whole PDF), otherwise the start of the text.
    static func brief(text: String, notes: [NoteSection], summary: [SummarySection]) -> String {
        let summaryText = summary.map { "\($0.label)\n\($0.text)" }
        let notesText = notes.map { "\($0.heading)\n" + $0.points.joined(separator: "\n") }
        let generated = (summaryText + notesText).joined(separator: "\n\n")
        return String((generated.isEmpty ? text : generated).prefix(3_000))
    }

    /// The PDF text, or the notes and summary when there is no text.
    static func text(original: String?, notes: [NoteSection], summary: [SummarySection]) -> String {
        let original = (original ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !original.isEmpty { return original }
        let summaryText = summary.map { "\($0.label)\n\($0.text)" }
        let notesText = notes.map { "\($0.heading)\n" + $0.points.joined(separator: "\n") }
        return (summaryText + notesText).joined(separator: "\n\n")
    }
}
