//
//  ChannelDetailViewModel.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  One open channel. The tutor sees members + materials and can remove
//  members and upload files. A student only sees the materials.
//

import Foundation
import Observation
import FirebaseFirestore

@MainActor
@Observable
final class ChannelDetailViewModel {
    /// var: the tutor can rename or archive it from the channel screen.
    private(set) var channel: ChannelModel
    var isSavingChannel = false
    let user: UserModel
    let isTutor: Bool

    var members: [ChannelMemberModel] = []
    var materials: [MaterialModel] = []
    var quizzes: [QuizModel] = []
    var isLoadingMaterials = true
    var isLoadingMembers = true
    var isUploading = false
    var banner: FeedbackMessage?

    @ObservationIgnored private var memberListener: ListenerRegistration?
    @ObservationIgnored private var materialListener: ListenerRegistration?
    @ObservationIgnored private var quizListener: ListenerRegistration?

    init(channel: ChannelModel, user: UserModel) {
        self.channel = channel
        self.user = user
        self.isTutor = (user.id == channel.tutorId)
    }

    var channelId: String { channel.id ?? "" }

    /// What a student sees in the Materials tab (tutors see everything).
    var visibleMaterials: [MaterialModel] {
        isTutor ? materials : materials.filter { $0.isVisibleToStudents() }
    }

    func material(id: String?) -> MaterialModel? {
        guard let id else { return nil }
        return materials.first { $0.id == id }
    }

    /// The assigned quiz made from this material, if any.
    func quiz(for material: MaterialModel?) -> QuizModel? {
        guard let quizId = material?.quizId else { return nil }
        return quizzes.first { $0.id.uuidString == quizId }
    }

    // MARK: - Listening

    func startListening() {
        guard !channelId.isEmpty else { return }

        if materialListener == nil {
            materialListener = ChannelService.shared.listenToMaterials(of: channelId) { [weak self] items in
                guard let self else { return }
                self.materials = items.sorted { ($0.createdAt ?? .distantFuture) > ($1.createdAt ?? .distantFuture) }
                self.isLoadingMaterials = false
            } onError: { [weak self] error in
                self?.isLoadingMaterials = false
                self?.banner = .error("Couldn't load materials", error.localizedDescription)
            }
        }

        if quizListener == nil {
            quizListener = ChannelService.shared.listenToQuizzes(of: channelId) { [weak self] items in
                self?.quizzes = items.sorted { $0.createdAt > $1.createdAt }
            } onError: { [weak self] error in
                self?.banner = .error("Couldn't load quizzes", error.localizedDescription)
            }
        }

        // Only the tutor is allowed to read the member list.
        if isTutor, memberListener == nil {
            memberListener = ChannelService.shared.listenToMembers(of: channelId) { [weak self] items in
                guard let self else { return }
                self.members = items.sorted { $0.fullName.localizedCaseInsensitiveCompare($1.fullName) == .orderedAscending }
                self.isLoadingMembers = false
            } onError: { [weak self] error in
                self?.isLoadingMembers = false
                self?.banner = .error("Couldn't load members", error.localizedDescription)
            }
        }
    }

    func stopListening() {
        materialListener?.remove(); materialListener = nil
        memberListener?.remove(); memberListener = nil
        quizListener?.remove(); quizListener = nil
    }

    // MARK: - Members

    func remove(_ member: ChannelMemberModel) async {
        guard isTutor, let uid = member.id else { return }
        do {
            try await ChannelService.shared.removeMember(uid: uid, from: channelId)
            banner = .success("Member removed", "\(member.fullName) can no longer see this channel.")
        } catch {
            banner = .error("Couldn't remove the member", error.localizedDescription)
        }
    }

    // MARK: - Materials

    @discardableResult
    func upload(title: String, fileURL: URL) async -> Bool {
        guard isTutor, !isUploading else { return false }
        isUploading = true
        defer { isUploading = false }

        var temporaryPDF: PickedPDF?
        defer { PDFTextExtractor.removeCopy(temporaryPDF) }

        do {
            // Validate the actual file, not just its extension, then read it locally.
            let picked = try await PDFTextExtractor.inspect(fileURL)
            temporaryPDF = picked
            guard !picked.isTooLarge, let localURL = picked.localURL else {
                throw ChannelError.fileTooLarge
            }

            let extractedText = try await PDFTextExtractor.extractText(from: localURL)
            let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let material = MaterialModel(
                title: cleanTitle.isEmpty ? picked.title : cleanTitle,
                fileName: picked.fileName,
                fileURL: "",
                extractedText: extractedText,
                kind: .pdf,
                sizeBytes: picked.sizeBytes,
                cloudinaryPublicId: "",
                cloudinaryResourceType: "",
                uploadedBy: user.id ?? "",
                uploadedByName: user.fullName)
            try await ChannelService.shared.addMaterial(material, to: channelId)
            banner = .success("PDF text extracted", "The PDF was not uploaded or saved.")
            return true
        } catch {
            banner = .error("Couldn't process PDF", error.localizedDescription)
            return false
        }
    }

    func delete(_ material: MaterialModel) async {
        guard isTutor, let id = material.id else { return }
        do {
            if let quizId = material.quizId {
                try? await ChannelService.shared.deleteQuiz(quizId, from: channelId)
            }
            try await ChannelService.shared.deleteMaterial(id: id, from: channelId)
            banner = .success("Material removed")
        } catch {
            banner = .error("Couldn't remove the material", error.localizedDescription)
        }
    }

    // MARK: - Tutor: edit, archive, delete the channel

    func updateChannel(name: String, description: String) async -> Bool {
        guard isTutor, !isSavingChannel else { return false }
        isSavingChannel = true
        defer { isSavingChannel = false }
        do {
            try await ChannelService.shared.updateChannel(channel, name: name, description: description)
            channel.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            channel.description = description.trimmingCharacters(in: .whitespacesAndNewlines)
            banner = .success("Channel updated")
            return true
        } catch {
            banner = .error("Couldn't update the channel", error.localizedDescription)
            return false
        }
    }

    func setArchived(_ archived: Bool) async {
        guard isTutor, !isSavingChannel else { return }
        isSavingChannel = true
        defer { isSavingChannel = false }
        do {
            try await ChannelService.shared.setArchived(archived, channel: channel)
            channel.archived = archived
            banner = archived
                ? .success("Channel archived", "Students can't see it and the join code is off.")
                : .success("Channel restored", "Students can see it and join with the code again.")
        } catch {
            banner = .error(archived ? "Couldn't archive the channel" : "Couldn't restore the channel",
                            error.localizedDescription)
        }
    }

    /// true when it was deleted (the screen then closes).
    func deleteChannel() async -> Bool {
        guard isTutor, !isSavingChannel else { return false }
        isSavingChannel = true
        defer { isSavingChannel = false }
        stopListening()
        do {
            try await ChannelService.shared.deleteChannel(channel)
            return true
        } catch {
            startListening()
            banner = .error("Couldn't delete the channel", error.localizedDescription)
            return false
        }
    }

    // MARK: - Student

    func leave() async -> Bool {
        guard !isTutor, let uid = user.id else { return false }
        do {
            try await ChannelService.shared.removeMember(uid: uid, from: channelId)
            return true
        } catch {
            banner = .error("Couldn't leave the channel", error.localizedDescription)
            return false
        }
    }
}
