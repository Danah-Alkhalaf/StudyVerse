//
//  ChannelService.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Every Firestore read and write for courses, channels, members and
//  materials lives here (same style as ChatService).
//

import Foundation
import FirebaseFirestore

@MainActor
final class ChannelService {
    static let shared = ChannelService()
    private let db = Firestore.firestore()
    private init() {}

    private var courses: CollectionReference { db.collection("courses") }
    private var channels: CollectionReference { db.collection("channels") }
    private var joinCodes: CollectionReference { db.collection("joinCodes") }

    private func members(of channelId: String) -> CollectionReference {
        channels.document(channelId).collection("members")
    }
    private func materials(of channelId: String) -> CollectionReference {
        channels.document(channelId).collection("materials")
    }

    // MARK: - Join codes

    static let codeLength = 6
    /// No 0/O or 1/I/L, so a code read aloud or from a screenshot isn't misread.
    private static let codeAlphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    static func randomCode() -> String {
        String((0..<codeLength).map { _ in codeAlphabet.randomElement() ?? "A" })
    }

    /// Uppercases and strips spaces / dashes so "k7m-2qx" still works.
    static func normalize(code: String) -> String {
        code.uppercased().filter { $0.isLetter || $0.isNumber }
    }

    // MARK: - Tutor: courses

    func createCourse(name: String, code: String, description: String, tutor: UserModel) async throws -> CourseModel {
        try requireTutor(tutor)
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { throw ChannelError.missingField("a course name") }

        var course = CourseModel.new(name: name, code: code, description: description, tutor: tutor)
        let ref = courses.document()
        let batch = db.batch()
        try batch.setData(from: course, forDocument: ref)
        try await batch.commit()
        course.id = ref.documentID
        return course
    }

    // MARK: - Tutor: channels

    /// Creates the channel AND its join-code lookup document in ONE transaction,
    /// so two channels can never end up with the same code.
    func createChannel(name: String, description: String, course: CourseModel, tutor: UserModel) async throws -> ChannelModel {
        try requireTutor(tutor)
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { throw ChannelError.missingField("a channel name") }
        guard course.id != nil else { throw ChannelError.missingField("a course") }

        let channelRef = channels.document()

        for _ in 0..<8 {
            let code = Self.randomCode()
            var channel = ChannelModel.new(name: name, description: description, course: course,
                                           tutor: tutor, joinCode: code)
            let record = JoinCodeRecord(channelId: channelRef.documentID,
                                        channelName: channel.name,
                                        courseName: course.name,
                                        tutorId: channel.tutorId,
                                        tutorName: channel.tutorName)
            let codeRef = joinCodes.document(code)
            let newChannel = channel

            do {
                let result = try await db.runTransaction { transaction, errorPointer -> Any? in
                    do {
                        if try transaction.getDocument(codeRef).exists {
                            return NSNumber(value: false)          // code already used, try another
                        }
                        try transaction.setData(from: newChannel, forDocument: channelRef)
                        try transaction.setData(from: record, forDocument: codeRef)
                        return NSNumber(value: true)
                    } catch {
                        errorPointer?.pointee = error as NSError
                        return nil
                    }
                }
                if (result as? NSNumber)?.boolValue == true {
                    channel.id = channelRef.documentID
                    return channel
                }
            } catch {
                throw error
            }
        }
        throw ChannelError.couldNotGenerateCode
    }

    // MARK: - Tutor: edit, archive, delete a channel

    /// Renames the channel and changes its description. The join-code record
    /// keeps a copy of the name (students see it before joining), so it changes too.
    func updateChannel(_ channel: ChannelModel, name: String, description: String) async throws {
        guard let channelId = channel.id else { throw ChannelError.missingField("a channel") }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { throw ChannelError.missingField("a channel name") }
        let cleanDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)

        let batch = db.batch()
        batch.updateData(["name": cleanName, "description": cleanDescription],
                         forDocument: channels.document(channelId))
        if !channel.isArchived {
            batch.setData(["channelName": cleanName], forDocument: joinCodes.document(channel.joinCode), merge: true)
        }
        try await batch.commit()
    }

    /// Archived: hidden from students and the join code stops working.
    /// Unarchived: visible again and the same join code works again.
    func setArchived(_ archived: Bool, channel: ChannelModel) async throws {
        guard let channelId = channel.id else { throw ChannelError.missingField("a channel") }
        let batch = db.batch()
        batch.updateData(["archived": archived], forDocument: channels.document(channelId))
        let codeRef = joinCodes.document(channel.joinCode)
        if archived {
            batch.deleteDocument(codeRef)
        } else {
            let record = JoinCodeRecord(channelId: channelId, channelName: channel.name,
                                        courseName: channel.courseName, tutorId: channel.tutorId,
                                        tutorName: channel.tutorName)
            try batch.setData(from: record, forDocument: codeRef)
        }
        try await batch.commit()
    }

    /// Deletes the channel for good: its members list, materials, quizzes (with
    /// students' attempts), the join code, and the notices students got from it.
    /// Firestore doesn't delete sub-collections by itself, so each is cleared here.
    func deleteChannel(_ channel: ChannelModel) async throws {
        guard let channelId = channel.id else { throw ChannelError.missingField("a channel") }
        let channelRef = channels.document(channelId)

        // Quizzes, and the attempts saved under each one
        let quizzes = try await channelRef.collection("quizzes").getDocuments()
        for quiz in quizzes.documents {
            if let attempts = try? await quiz.reference.collection("attempts").getDocuments() {
                try await deleteAll(attempts.documents.map(\.reference))
            }
        }
        try await deleteAll(quizzes.documents.map(\.reference))

        // Materials and members
        try await deleteAll(try await materials(of: channelId).getDocuments().documents.map(\.reference))
        try await deleteAll(try await members(of: channelId).getDocuments().documents.map(\.reference))

        // Notices students got from this channel (best effort)
        for uid in channel.memberIds {
            let notices = db.collection("users").document(uid).collection("notifications")
            if let found = try? await notices.whereField("channelId", isEqualTo: channelId).getDocuments() {
                try? await deleteAll(found.documents.map(\.reference))
            }
        }

        // The join code and the channel itself
        let batch = db.batch()
        batch.deleteDocument(joinCodes.document(channel.joinCode))
        batch.deleteDocument(channelRef)
        try await batch.commit()
    }

    /// Deletes documents in batches (Firestore allows 500 writes per batch).
    private func deleteAll(_ references: [DocumentReference]) async throws {
        for start in stride(from: 0, to: references.count, by: 450) {
            let batch = db.batch()
            references[start..<min(start + 450, references.count)].forEach { batch.deleteDocument($0) }
            try await batch.commit()
        }
    }

    // MARK: - Real-time lists

    func listenToCourses(ofTutor tutorId: String,
                         onChange: @escaping ([CourseModel]) -> Void,
                         onError: @escaping (Error) -> Void = { _ in }) -> ListenerRegistration {
        listen(courses.whereField("tutorId", isEqualTo: tutorId), label: "Courses",
               onChange: onChange, onError: onError)
    }

    func listenToChannels(ofTutor tutorId: String,
                          onChange: @escaping ([ChannelModel]) -> Void,
                          onError: @escaping (Error) -> Void = { _ in }) -> ListenerRegistration {
        listen(channels.whereField("tutorId", isEqualTo: tutorId), label: "Tutor channels",
               onChange: onChange, onError: onError)
    }

    func listenToChannels(ofStudent studentId: String,
                          onChange: @escaping ([ChannelModel]) -> Void,
                          onError: @escaping (Error) -> Void = { _ in }) -> ListenerRegistration {
        listen(channels.whereField("memberIds", arrayContains: studentId), label: "Student channels",
               onChange: onChange, onError: onError)
    }

    func listenToMembers(of channelId: String,
                         onChange: @escaping ([ChannelMemberModel]) -> Void,
                         onError: @escaping (Error) -> Void = { _ in }) -> ListenerRegistration {
        listen(members(of: channelId), label: "Members", onChange: onChange, onError: onError)
    }

    func listenToMaterials(of channelId: String,
                           onChange: @escaping ([MaterialModel]) -> Void,
                           onError: @escaping (Error) -> Void = { _ in }) -> ListenerRegistration {
        listen(materials(of: channelId), label: "Materials", onChange: onChange, onError: onError)
    }

    private func listen<T: Decodable>(_ query: Query,
                                      label: String,
                                      onChange: @escaping ([T]) -> Void,
                                      onError: @escaping (Error) -> Void) -> ListenerRegistration {
        query.addSnapshotListener { snapshot, error in
            if let error {
                print("❌ \(label) listener error:", error.localizedDescription)
                onError(error)
                return
            }
            let items: [T] = snapshot?.documents.compactMap { document in
                do {
                    return try document.data(as: T.self, with: .estimate)
                } catch {
                    print("❌ Couldn't read \(label) \(document.documentID):", error)
                    return nil
                }
            } ?? []
            onChange(items)
        }
    }

    // MARK: - Student: join

    /// Looks a code up without joining (used to show "Join Data Structures?").
    func lookUp(joinCode raw: String) async throws -> JoinCodeRecord {
        let code = Self.normalize(code: raw)
        guard code.count == Self.codeLength else { throw ChannelError.invalidCode }
        let snapshot = try await joinCodes.document(code).getDocument()
        guard snapshot.exists, let record = try? snapshot.data(as: JoinCodeRecord.self) else {
            throw ChannelError.invalidCode
        }
        return record
    }

    @discardableResult
    func join(code: String, student: UserModel) async throws -> JoinCodeRecord {
        guard let uid = student.id else { throw ChannelError.notLoggedIn }
        let record = try await lookUp(joinCode: code)
        guard record.tutorId != uid else { throw ChannelError.ownChannel }

        let memberRef = members(of: record.channelId).document(uid)
        if try await memberRef.getDocument().exists { throw ChannelError.alreadyMember }

        let batch = db.batch()
        batch.updateData(["memberIds": FieldValue.arrayUnion([uid])],
                         forDocument: channels.document(record.channelId))
        try batch.setData(from: ChannelMemberModel.new(from: student), forDocument: memberRef)
        try await batch.commit()
        return record
    }

    // MARK: - Remove member / leave

    /// Used by the tutor ("Remove") and by a student ("Leave channel").
    func removeMember(uid: String, from channelId: String) async throws {
        let batch = db.batch()
        batch.updateData(["memberIds": FieldValue.arrayRemove([uid])],
                         forDocument: channels.document(channelId))
        batch.deleteDocument(members(of: channelId).document(uid))
        try await batch.commit()
    }

    // MARK: - Materials

    func addMaterial(_ material: MaterialModel, to channelId: String) async throws {
        let batch = db.batch()
        try batch.setData(from: material, forDocument: materials(of: channelId).document())
        try await batch.commit()
    }

    /// Removes the Firestore record. (The file stays on Cloudinary: deleting
    /// there needs the api secret, which must never be inside the app.)
    func deleteMaterial(id: String, from channelId: String) async throws {
        try await materials(of: channelId).document(id).delete()
    }

    // MARK: - Helpers

    private func requireTutor(_ tutor: UserModel) throws {
        guard tutor.id != nil else { throw ChannelError.notLoggedIn }
        guard tutor.role == .tutor else { throw ChannelError.notTutor }
    }
}
