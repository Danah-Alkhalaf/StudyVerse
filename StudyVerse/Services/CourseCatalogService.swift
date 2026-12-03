//
//  CourseCatalogService.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Read-only lookups for "Add course → Browse": every course, and the
//  channels inside one course. Joining still goes through Dana's
//  ChannelService.join(code:student:), so there is one way to join.
//
//  Firestore paths read: courses/{courseId}, channels (where courseId == …)
//

import Foundation
import FirebaseFirestore

@MainActor
final class CourseCatalogService {
    static let shared = CourseCatalogService()
    private let db = Firestore.firestore()
    private init() {}

    /// All courses, A to Z (capped so a big catalogue can't flood the app).
    func allCourses(limit: Int = 100) async throws -> [CourseModel] {
        let snapshot = try await db.collection("courses")
            .order(by: "name")
            .limit(to: limit)
            .getDocuments()
        return snapshot.documents.compactMap { try? $0.data(as: CourseModel.self) }
    }

    /// The channels of one course, A to Z.
    func channels(inCourse courseId: String) async throws -> [ChannelModel] {
        let snapshot = try await db.collection("channels")
            .whereField("courseId", isEqualTo: courseId)
            .getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: ChannelModel.self) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
