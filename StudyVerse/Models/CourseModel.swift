//
//  CourseModel.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  A subject, e.g. "IT8108 · Data Structures". One course can have many
//  channels (see ChannelModel). Students see a course in their Courses tab
//  once they join one of its channels.
//
//  Firestore path: courses/{courseId}
//

import Foundation
import FirebaseFirestore
import Combine

struct CourseModel: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var name: String
    var code: String                // e.g. "IT8108" (can be empty)
    var description: String
    var tutorId: String             // uid of the tutor who created it
    var tutorName: String
    @ServerTimestamp var createdAt: Date?

    /// "IT8108 · Data Structures", or just the name when there is no code.
    var title: String { code.isEmpty ? name : "\(code) · \(name)" }

    static func new(name: String, code: String, description: String, tutor: UserModel) -> CourseModel {
        CourseModel(name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                    code: code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                    description: description.trimmingCharacters(in: .whitespacesAndNewlines),
                    tutorId: tutor.id ?? "",
                    tutorName: tutor.fullName)
    }

    static let preview = CourseModel(id: "course-1", name: "Data Structures", code: "IT8108",
                                     description: "Lists, trees, graphs and complexity.",
                                     tutorId: "tutor-1", tutorName: "Dana Alkhalaf")
}
