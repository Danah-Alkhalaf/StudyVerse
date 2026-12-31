//
//  ChannelModel.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  A channel is a tutor's space inside a course. The tutor uploads material
//  there and students join with a 6-character join code.
//
//  Firestore layout
//    channels/{channelId}                 -> ChannelModel
//    channels/{channelId}/members/{uid}   -> ChannelMemberModel
//    channels/{channelId}/materials/{id}  -> MaterialModel
//    joinCodes/{CODE}                     -> JoinCodeRecord (lets a student
//                                            find a channel from its code)
//

import Foundation
import FirebaseFirestore
import Combine

struct ChannelModel: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var courseId: String
    var courseName: String          // copied from the course so lists need no extra read
    var courseCode: String
    var name: String
    var description: String
    var tutorId: String
    var tutorName: String
    var joinCode: String
    var memberIds: [String]         // students only (the tutor is not in here)
    @ServerTimestamp var createdAt: Date?
    /// Archived channels are hidden from students and can't be joined.
    /// Optional so channels saved before this field existed still load.
    var archived: Bool? = nil

    var memberCount: Int { memberIds.count }
    var isArchived: Bool { archived == true }

    static func new(name: String, description: String, course: CourseModel,
                    tutor: UserModel, joinCode: String) -> ChannelModel {
        ChannelModel(courseId: course.id ?? "",
                     courseName: course.name,
                     courseCode: course.code,
                     name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                     description: description.trimmingCharacters(in: .whitespacesAndNewlines),
                     tutorId: tutor.id ?? "",
                     tutorName: tutor.fullName,
                     joinCode: joinCode,
                     memberIds: [])
    }

    static let preview = ChannelModel(id: "channel-1", courseId: "course-1", courseName: "Data Structures",
                                      courseCode: "IT8108", name: "Section A – Sunday",
                                      description: "Weekly revision material.", tutorId: "tutor-1",
                                      tutorName: "Dana Alkhalaf", joinCode: "K7M2QX",
                                      memberIds: ["s1", "s2", "s3"])
}

/// One student inside a channel. The document id is the student's uid.
struct ChannelMemberModel: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var fullName: String
    var username: String
    @ServerTimestamp var joinedAt: Date?

    var handle: String { username.isEmpty ? fullName : "@\(username)" }

    var initials: String {
        let words = PersonName.withoutTitle(fullName).split(separator: " ").prefix(2)
        let letters = words.compactMap { $0.first }.map(String.init).joined().uppercased()
        return letters.isEmpty ? String(username.prefix(2)).uppercased() : letters
    }

    static func new(from student: UserModel) -> ChannelMemberModel {
        ChannelMemberModel(fullName: student.fullName, username: student.username)
    }
}

/// What a student can see about a channel BEFORE joining it.
/// Document id = the join code, so looking it up is a single read.
struct JoinCodeRecord: Codable, Equatable {
    var channelId: String
    var channelName: String
    var courseName: String
    var tutorId: String
    var tutorName: String
}
