//
//  CloudinaryService.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Uploads a file to Cloudinary with a plain URLSession request (no extra
//  package needed) and returns the link to save in Firestore.
//
//  Uses an UNSIGNED upload preset, so the app never holds the api secret.
//  Docs: https://cloudinary.com/documentation/upload_images#unsigned_upload
//

import Foundation

struct CloudinaryUploadResult {
    let url: String
    let publicId: String
    let resourceType: String
    let bytes: Int
}

@MainActor
final class CloudinaryService {
    static let shared = CloudinaryService()
    private init() {}

    /// Cloudinary's free plan accepts files up to 10 MB.
    static let maxFileBytes = 10 * 1024 * 1024

    private struct UploadResponse: Decodable {
        let secureURL: String
        let publicID: String
        let resourceType: String
        let bytes: Int?

        enum CodingKeys: String, CodingKey {
            case secureURL = "secure_url"
            case publicID = "public_id"
            case resourceType = "resource_type"
            case bytes
        }
    }

    private struct ErrorResponse: Decodable {
        struct Inner: Decodable { let message: String }
        let error: Inner
    }

    func upload(data: Data, fileName: String, mimeType: String) async throws -> CloudinaryUploadResult {
        guard CloudinaryConfig.isConfigured else { throw ChannelError.cloudinaryNotConfigured }
        guard data.count <= Self.maxFileBytes else { throw ChannelError.fileTooLarge }
        guard let url = URL(string: "https://api.cloudinary.com/v1_1/\(CloudinaryConfig.cloudName)/auto/upload") else {
            throw ChannelError.uploadFailed("Bad Cloudinary cloud name.")
        }

        let boundary = "StudyVerse-\(UUID().uuidString)"
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func addField(_ name: String, _ value: String) {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }
        addField("upload_preset", CloudinaryConfig.uploadPreset)
        addField("folder", CloudinaryConfig.folder)

        let safeName = fileName.replacingOccurrences(of: "\"", with: "")
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"\(safeName)\"\r\n".utf8))
        body.append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        do {
            let (responseData, response) = try await URLSession.shared.upload(for: request, from: body)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0

            guard (200..<300).contains(status) else {
                let message = (try? JSONDecoder().decode(ErrorResponse.self, from: responseData))?.error.message
                throw ChannelError.uploadFailed(message ?? "Server answered \(status).")
            }
            let decoded = try JSONDecoder().decode(UploadResponse.self, from: responseData)
            return CloudinaryUploadResult(url: decoded.secureURL,
                                          publicId: decoded.publicID,
                                          resourceType: decoded.resourceType,
                                          bytes: decoded.bytes ?? data.count)
        } catch let error as ChannelError {
            throw error
        } catch {
            throw ChannelError.uploadFailed(error.localizedDescription)
        }
    }
}
