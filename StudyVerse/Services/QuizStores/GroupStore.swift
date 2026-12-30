//
//  GroupStore.swift
//  StudyVerse
//
//  Created by Noori on 22/11/2026.
//
//  The groups the student is in, kept in sync with Firestore so every phone in
//  a lobby sees the same members, the host's Start and the live ranking.
//
//  In the app, call `connect()` (StudentCoursesTab does). Previews skip that and
//  keep everything in memory, so they never touch Firestore.
//

import Foundation
import Combine
import FirebaseAuth
import FirebaseFirestore

/// What happened when someone tried to join with a code.
enum JoinResult {
    case joined(GroupModel)
    case notFound
    case full
    case alreadyStarted
}

@MainActor
final class GroupStore: ObservableObject {
    /// Groups the student is in, newest first.
    @Published private(set) var groups: [GroupModel]
    /// Finished results for each group (filled while its lobby or ranking is open).
    @Published private(set) var results: [UUID: [GroupPlayerResult]] = [:]
    /// Live mode: each player's progress in the game being played (filled while it's open).
    @Published private(set) var liveProgress: [UUID: [LivePlayerProgress]] = [:]
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    /// The signed-in student's ID ("preview-user" in previews).
    private(set) var userID: String
    /// True while groups are read from (and saved to) Firestore.
    private(set) var isConnected = false

    private var groupsListener: ListenerRegistration?
    private var resultListeners: [UUID: ListenerRegistration] = [:]
    private var liveListeners: [UUID: ListenerRegistration] = [:]

    private static var collection: CollectionReference {
        Firestore.firestore().collection("quizGroups")
    }

    /// Previews / tests: keeps `groups` in memory only.
    init(groups: [GroupModel] = [], userID: String = "preview-user") {
        self.groups = groups
        self.userID = userID
    }

    // MARK: - Account

    /// Starts listening to the groups the signed-in student is in.
    /// Does nothing if no one is signed in.
    func connect() {
        guard groupsListener == nil, let uid = Auth.auth().currentUser?.uid else { return }
        userID = uid
        isConnected = true
        isLoading = true
        groups = []

        groupsListener = Self.collection
            .whereField("memberIDs", arrayContains: uid)
            .addSnapshotListener { [weak self] snapshot, error in
                let message = error?.localizedDescription
                let items = snapshot?.documents.compactMap { try? $0.data(as: GroupModel.self) } ?? []
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isLoading = false
                    if let message {
                        self.errorMessage = message
                        return
                    }
                    self.groups = items.sorted { $0.createdAt > $1.createdAt }
                }
            }
    }

    /// Stops every listener (e.g. when the tab goes away).
    func disconnect() {
        groupsListener?.remove()
        groupsListener = nil
        resultListeners.values.forEach { $0.remove() }
        resultListeners = [:]
        liveListeners.values.forEach { $0.remove() }
        liveListeners = [:]
        isConnected = false
    }

    /// Pull to refresh: reads the groups once (the listener already keeps them live).
    func refresh() async {
        guard isConnected else { return }
        do {
            let snapshot = try await Self.collection
                .whereField("memberIDs", arrayContains: userID)
                .getDocuments()
            groups = snapshot.documents
                .compactMap { try? $0.data(as: GroupModel.self) }
                .sorted { $0.createdAt > $1.createdAt }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Reading

    /// Always the latest version of the group (with current members and status).
    func group(id: UUID) -> GroupModel? {
        groups.first { $0.id == id }
    }

    func isHost(of group: GroupModel) -> Bool { group.isHost(userID) }

    func isMember(of group: GroupModel) -> Bool { group.contains(userID) }

    // MARK: - Create

    /// Saves a new group. If another open group already uses its code, it gets a new one.
    /// Returns the group as saved.
    func create(_ group: GroupModel) async throws -> GroupModel {
        var group = group
        if isConnected {
            var tries = 0
            while try await isCodeTaken(group.inviteCode), tries < 5 {
                group.inviteCode = Self.randomCode()
                tries += 1
            }
            try await Self.collection.document(group.id.uuidString).setData(from: group)
        }
        upsert(group)
        return group
    }

    // MARK: - Join

    /// Adds the student to the open group with this code (if it exists, has room and hasn't started).
    func join(code: String, name: String) async throws -> JoinResult {
        let code = code.uppercased()
        guard isConnected else { return joinLocally(code: code, name: name) }

        let snapshot = try await Self.collection
            .whereField("inviteCode", isEqualTo: code)
            .getDocuments()
        let found = snapshot.documents.compactMap { try? $0.data(as: GroupModel.self) }
        guard let match = found.first(where: { $0.status == .waiting }) ?? found.first else {
            return .notFound
        }

        let ref = Self.collection.document(match.id.uuidString)
        let uid = userID

        // A transaction, so two friends joining at once can't overfill the group.
        let outcome = try await Firestore.firestore().runTransaction { transaction, errorPointer -> Any? in
            do {
                let group = try transaction.getDocument(ref).data(as: GroupModel.self)
                if group.contains(uid) { return "joined" }
                if group.hasStarted { return "started" }
                if group.isFull { return "full" }
                transaction.updateData([
                    "memberIDs": group.memberIDs + [uid],
                    "memberNames": group.memberNames + [name]
                ], forDocument: ref)
                return "joined"
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }

        switch outcome as? String {
        case "started": return .alreadyStarted
        case "full":    return .full
        case "joined":
            let group = try await ref.getDocument(as: GroupModel.self)
            upsert(group)
            return .joined(group)
        default:
            return .notFound
        }
    }

    // MARK: - Leave / delete

    /// A player leaves. If the host leaves, the group is deleted for everyone
    /// (that's also how the host removes a finished group).
    /// In a live quiz the other phones see the group disappear and end the quiz
    /// ("The quiz has ended", LiveQuizView).
    func leave(groupID: UUID) async {
        guard let group = self.group(id: groupID) else { return }
        let uid = userID

        // Update this phone straight away.
        groups.removeAll { $0.id == groupID }
        stopListeningToResults(of: groupID)
        stopListeningToLive(of: groupID)
        results[groupID] = nil
        liveProgress[groupID] = nil

        guard isConnected else { return }
        let ref = Self.collection.document(groupID.uuidString)

        do {
            if group.isHost(uid) {
                try await ref.delete()
            } else {
                _ = try await Firestore.firestore().runTransaction { transaction, errorPointer -> Any? in
                    do {
                        let latest = try transaction.getDocument(ref).data(as: GroupModel.self)
                        guard let index = latest.memberIDs.firstIndex(of: uid) else { return nil }
                        var ids = latest.memberIDs
                        var names = latest.memberNames
                        ids.remove(at: index)
                        if names.indices.contains(index) { names.remove(at: index) }
                        transaction.updateData(["memberIDs": ids, "memberNames": names], forDocument: ref)
                        return nil
                    } catch {
                        errorPointer?.pointee = error as NSError
                        return nil
                    }
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Remove a player (host)

    /// Takes a player out of the group, e.g. when their quiz won't open.
    /// It isn't a ban: they can join again with the same code whenever the lobby
    /// is open (before the first round, or between rounds after Play again).
    func removeMember(_ memberID: String, from groupID: UUID) async throws {
        guard var group = self.group(id: groupID), group.isHost(userID), memberID != userID,
              let index = group.memberIDs.firstIndex(of: memberID) else { return }

        // Update this phone straight away.
        group.memberIDs.remove(at: index)
        if group.memberNames.indices.contains(index) { group.memberNames.remove(at: index) }
        upsert(group)

        guard isConnected else { return }
        let ref = Self.collection.document(groupID.uuidString)
        _ = try await Firestore.firestore().runTransaction { transaction, errorPointer -> Any? in
            do {
                let latest = try transaction.getDocument(ref).data(as: GroupModel.self)
                guard let index = latest.memberIDs.firstIndex(of: memberID) else { return nil }
                var ids = latest.memberIDs
                var names = latest.memberNames
                ids.remove(at: index)
                if names.indices.contains(index) { names.remove(at: index) }
                transaction.updateData(["memberIDs": ids, "memberNames": names], forDocument: ref)
                return nil
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
    }

    // MARK: - Start (host)

    /// Tells every phone in the lobby to start the quiz.
    /// In live mode it also starts question 1 for everyone.
    func start(groupID: UUID) async throws {
        guard var group = self.group(id: groupID), group.isHost(userID) else { return }
        let now = Date()
        group.status = .playing
        group.startedAt = now
        var changes: [String: Any] = [
            "status": GroupModel.Status.playing.rawValue,
            "startedAt": Timestamp(date: now)
        ]
        if group.liveMode {
            group.liveQuestion = 0
            group.livePhase = .answering
            group.questionStartedAt = now
            changes["liveQuestion"] = 0
            changes["livePhase"] = GroupModel.LivePhase.answering.rawValue
            changes["questionStartedAt"] = Timestamp(date: now)
        }
        upsert(group)

        guard isConnected else { return }
        try await Self.collection.document(groupID.uuidString).updateData(changes)
    }

    // MARK: - Live mode (the host's phone moves everyone along)

    /// Shows the right answer and the scores on every phone.
    func revealLiveAnswer(groupID: UUID) async {
        await updateLive(groupID: groupID) { group, changes in
            guard group.livePhase == .answering else { return false }
            group.livePhase = .reveal
            changes["livePhase"] = GroupModel.LivePhase.reveal.rawValue
            return true
        }
    }

    /// Moves everyone to the next question, or ends the game after the last one.
    func nextLiveQuestion(groupID: UUID) async {
        await updateLive(groupID: groupID) { group, changes in
            guard group.livePhase == .reveal else { return false }
            let next = (group.liveQuestion ?? 0) + 1
            if next >= (group.quiz?.questionCount ?? 0) {
                group.livePhase = .finished
                changes["livePhase"] = GroupModel.LivePhase.finished.rawValue
            } else {
                let now = Date()
                group.liveQuestion = next
                group.livePhase = .answering
                group.questionStartedAt = now
                changes["liveQuestion"] = next
                changes["livePhase"] = GroupModel.LivePhase.answering.rawValue
                changes["questionStartedAt"] = Timestamp(date: now)
            }
            return true
        }
    }

    /// Host only: changes the live fields on this phone straight away, then in Firestore.
    private func updateLive(groupID: UUID,
                            _ change: (inout GroupModel, inout [String: Any]) -> Bool) async {
        guard var group = self.group(id: groupID), group.isHost(userID) else { return }
        var changes: [String: Any] = [:]
        guard change(&group, &changes) else { return }
        upsert(group)

        guard isConnected else { return }
        do {
            try await Self.collection.document(groupID.uuidString).updateData(changes)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Keeps `liveProgress[groupID]` up to date while a live game is open.
    func listenToLive(of groupID: UUID) {
        guard isConnected, liveListeners[groupID] == nil else { return }
        liveListeners[groupID] = Self.collection
            .document(groupID.uuidString)
            .collection("live")
            .addSnapshotListener { [weak self] snapshot, _ in
                let items = snapshot?.documents.compactMap { try? $0.data(as: LivePlayerProgress.self) } ?? []
                Task { @MainActor [weak self] in
                    self?.liveProgress[groupID] = items
                }
            }
    }

    func stopListeningToLive(of groupID: UUID) {
        liveListeners[groupID]?.remove()
        liveListeners[groupID] = nil
    }

    /// Saves this player's live progress (after each answer), so everyone sees it.
    func sendLiveProgress(groupID: UUID, playerName: String,
                          answeredQuestion: Int, points: Int, lastCorrect: Bool) async {
        let round = self.group(id: groupID)?.currentRound ?? 1
        let entry = LivePlayerProgress(playerID: userID, playerName: playerName, round: round,
                                       answeredQuestion: answeredQuestion, points: points,
                                       lastCorrect: lastCorrect)
        var list = liveProgress[groupID] ?? []
        list.removeAll { $0.playerID == entry.playerID }
        list.append(entry)
        liveProgress[groupID] = list

        guard isConnected else { return }
        do {
            try await Self.collection
                .document(groupID.uuidString)
                .collection("live")
                .document(userID)
                .setData(from: entry)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Live progress from the round being played now.
    func currentLiveProgress(in groupID: UUID) -> [LivePlayerProgress] {
        let round = self.group(id: groupID)?.currentRound ?? 1
        return (liveProgress[groupID] ?? []).filter { $0.round == round }
    }

    // MARK: - Play again (host)

    /// Starts a new round with the same group: back to the lobby, same invite code.
    /// Everyone still in the group stays, new people can join with the code, and
    /// anyone can leave before the host taps Start. Pass a quiz to play a different one,
    /// and `isLive` to switch live mode on or off for the new round.
    func playAgain(groupID: UUID, quiz: QuizModel? = nil, isLive: Bool? = nil) async throws {
        guard var group = self.group(id: groupID), group.isHost(userID) else { return }
        let nextRound = group.currentRound + 1
        let live = isLive ?? group.liveMode
        group.status = .waiting
        group.startedAt = nil
        group.round = nextRound
        group.isLive = live
        group.liveQuestion = nil
        group.livePhase = nil
        group.questionStartedAt = nil
        if let quiz {
            group.quiz = quiz
            group.quizID = quiz.id
        }
        upsert(group)

        guard isConnected else { return }
        var changes: [String: Any] = [
            "status": GroupModel.Status.waiting.rawValue,
            "startedAt": FieldValue.delete(),
            "round": nextRound,
            "isLive": live,
            "liveQuestion": FieldValue.delete(),
            "livePhase": FieldValue.delete(),
            "questionStartedAt": FieldValue.delete()
        ]
        if let quiz {
            changes["quiz"] = try Firestore.Encoder().encode(quiz)
            changes["quizID"] = quiz.id.uuidString
        }
        try await Self.collection.document(groupID.uuidString).updateData(changes)
    }

    // MARK: - Results

    /// Keeps `results[groupID]` live while the lobby or ranking is open.
    func listenToResults(of groupID: UUID) {
        guard isConnected, resultListeners[groupID] == nil else { return }
        resultListeners[groupID] = Self.collection
            .document(groupID.uuidString)
            .collection("results")
            .addSnapshotListener { [weak self] snapshot, _ in
                let items = snapshot?.documents.compactMap { try? $0.data(as: GroupPlayerResult.self) } ?? []
                Task { @MainActor [weak self] in
                    self?.results[groupID] = items
                }
            }
    }

    func stopListeningToResults(of groupID: UUID) {
        resultListeners[groupID]?.remove()
        resultListeners[groupID] = nil
    }

    /// Saves the student's finished quiz so everyone's ranking updates.
    /// (It replaces their result from an earlier round.)
    func submit(_ result: QuizResultModel, groupID: UUID, playerName: String) async {
        let round = self.group(id: groupID)?.currentRound ?? 1
        let entry = GroupPlayerResult(playerID: userID, playerName: playerName, result: result, round: round)
        var list = results[groupID] ?? []
        list.removeAll { $0.playerID == entry.playerID }
        list.append(entry)
        results[groupID] = list

        guard isConnected else { return }
        do {
            try await Self.collection
                .document(groupID.uuidString)
                .collection("results")
                .document(userID)
                .setData(from: entry)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Results from the round being played now (older rounds are ignored).
    func currentResults(in groupID: UUID) -> [GroupPlayerResult] {
        let round = self.group(id: groupID)?.currentRound ?? 1
        return (results[groupID] ?? []).filter { $0.roundNumber == round }
    }

    /// The student's own result in this round, if they finished.
    func myResult(in groupID: UUID) -> GroupPlayerResult? {
        currentResults(in: groupID).first { $0.playerID == userID }
    }

    /// Everyone in the group, ranked for this round (players still playing go last).
    func ranking(for groupID: UUID) -> QuizRanking {
        let finished = currentResults(in: groupID)
        var entries: [QuizRanking.Entry] = []

        if let group = self.group(id: groupID) {
            for member in group.members {
                let result = finished.first { $0.playerID == member.id }?.result
                entries.append(QuizRanking.Entry(playerName: member.name, result: result))
            }
        }
        // People who finished and then left the group still count.
        for entry in finished where !entries.contains(where: { $0.playerName == entry.playerName }) {
            entries.append(QuizRanking.Entry(playerName: entry.playerName, result: entry.result))
        }
        return QuizRanking(entries: entries)
    }

    // MARK: - Invite codes

    /// A random 6-character code that none of these groups use.
    /// (Firestore is checked again when the group is saved.)
    func makeUniqueInviteCode(length: Int = 6) -> String {
        var code: String
        repeat {
            code = Self.randomCode(length: length)
        } while groups.contains { $0.inviteCode == code }
        return code
    }

    /// Skips look-alike characters (O/0, I/1) so codes are easy to read.
    private static func randomCode(length: Int = 6) -> String {
        let characters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<length).map { _ in characters.randomElement()! })
    }

    private func isCodeTaken(_ code: String) async throws -> Bool {
        let snapshot = try await Self.collection
            .whereField("inviteCode", isEqualTo: code)
            .getDocuments()
        return snapshot.documents.contains { document in
            (document.data()["status"] as? String) == GroupModel.Status.waiting.rawValue
        }
    }

    // MARK: - Local helpers

    /// Adds the group, or replaces the old copy of it.
    private func upsert(_ group: GroupModel) {
        if let index = groups.firstIndex(where: { $0.id == group.id }) {
            groups[index] = group
        } else {
            groups.insert(group, at: 0)
        }
    }

    /// Previews / tests only.
    private func joinLocally(code: String, name: String) -> JoinResult {
        guard let index = groups.firstIndex(where: { $0.inviteCode == code }) else { return .notFound }
        if groups[index].contains(userID) { return .joined(groups[index]) }
        if groups[index].hasStarted { return .alreadyStarted }
        if groups[index].isFull { return .full }
        groups[index].memberIDs.append(userID)
        groups[index].memberNames.append(name)
        return .joined(groups[index])
    }
}
