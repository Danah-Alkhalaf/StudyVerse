//
//  GroupPhoto.swift
//  StudyVerse
//
//  Owner: Malak
//
//  A group photo, made small enough to save inside the group's Firestore
//  document (chats/{chatId}.groupPhoto), so no file storage is needed:
//  a square JPEG of 320×320 pixels, at most 80 KB, saved as base64 text.
//  The same approach as the tutor proof file and report screenshot.
//

import Foundation
import UIKit
import PhotosUI
import SwiftUI

nonisolated enum GroupPhoto {
    static let maxBytes = 80 * 1024
    static let side: CGFloat = 320

    nonisolated enum Failure: LocalizedError {
        case unreadable, tooLarge
        var errorDescription: String? {
            switch self {
            case .unreadable: return "Couldn't open that photo. Try another one."
            case .tooLarge:   return "That photo is too large. Try another one."
            }
        }
    }

    // MARK: - Making a photo

    /// Turns a photo from the picker into the small base64 JPEG to save.
    static func make(from item: PhotosPickerItem) async throws -> String {
        guard let data = try await item.loadTransferable(type: Data.self) else { throw Failure.unreadable }
        return try await Task.detached(priority: .userInitiated) { try encode(data) }.value
    }

    private static func encode(_ data: Data) throws -> String {
        guard let image = UIImage(data: data) else { throw Failure.unreadable }
        let square = squareCrop(image)
        for quality in [0.8, 0.65, 0.5, 0.35] as [CGFloat] {
            if let jpeg = square.jpegData(compressionQuality: quality), jpeg.count <= maxBytes {
                return jpeg.base64EncodedString()
            }
        }
        throw Failure.tooLarge
    }

    /// Fills a 320×320 square from the middle of the photo.
    private static func squareCrop(_ image: UIImage) -> UIImage {
        let size = image.size
        let scale = side / max(min(size.width, size.height), 1)
        let drawSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(x: (side - drawSize.width) / 2, y: (side - drawSize.height) / 2,
                                  width: drawSize.width, height: drawSize.height))
        }
    }

    // MARK: - Showing a photo

    private static let cache = NSCache<NSString, UIImage>()

    /// The saved photo as an image (decoded once, then kept in memory).
    static func image(from base64: String?) -> UIImage? {
        guard let base64, !base64.isEmpty else { return nil }
        let key = base64 as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let data = Data(base64Encoded: base64), let image = UIImage(data: data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}
