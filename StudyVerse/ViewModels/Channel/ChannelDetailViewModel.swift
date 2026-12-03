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
import UniformTypeIdentifiers
import FirebaseFirestore

@MainActor
@Observable
final class ChannelDetailViewModel {
    let channel: ChannelModel
    let user: UserModel
    let isTutor: Bool

    var members: [ChannelMemberModel] = []
    var materials: [MaterialModel] = []
    var isLoadingMaterials = true
    var isLoadingMembers = true
    var isUploading = false
    var banner: FeedbackMessage?

    @ObservationIgnored private var memberListener: ListenerRegistration?
    @ObservationIgnored private var materialListener: ListenerRegistration?

    init(channel: ChannelModel, user: UserModel) {
        self.channel = channel
        self.user = user
        self.isTutor = (user.id == channel.tutorId)
    }

    private var channelId: String { channel.id ?? "" }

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

        let accessing = fileURL.startAccessingSecurityScopedResource()
        defer { if accessing { fileURL.stopAccessingSecurityScopedResource() } }

        do {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
               size > CloudinaryService.maxFileBytes {
                throw ChannelError.fileTooLarge
            }
            let data = try Data(contentsOf: fileURL)
            let fileName = fileURL.lastPathComponent
            let mime = UTType(filenameExtension: fileURL.pathExtension)?.preferredMIMEType
                ?? "application/octet-stream"

            let result = try await CloudinaryService.shared.upload(data: data, fileName: fileName, mimeType: mime)

            let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let material = MaterialModel(
                title: cleanTitle.isEmpty ? fileName : cleanTitle,
                fileName: fileName,
                fileURL: result.url,
                kind: MaterialKind(fileName: fileName),
                sizeBytes: result.bytes,
                cloudinaryPublicId: result.publicId,
                cloudinaryResourceType: result.resourceType,
                uploadedBy: user.id ?? "",
                uploadedByName: user.fullName)
            try await ChannelService.shared.addMaterial(material, to: channelId)
            banner = .success("Material uploaded", material.title)
            return true
        } catch {
            banner = .error("Upload failed", error.localizedDescription)
            return false
        }
    }

    func delete(_ material: MaterialModel) async {
        guard isTutor, let id = material.id else { return }
        do {
            try await ChannelService.shared.deleteMaterial(id: id, from: channelId)
            banner = .success("Material removed")
        } catch {
            banner = .error("Couldn't remove the material", error.localizedDescription)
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
