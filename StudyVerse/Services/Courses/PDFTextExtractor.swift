//
//  PDFTextExtractor.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Checks a PDF the student picked and reads its text ON THE PHONE with
//  Apple's PDFKit. The file itself is never uploaded or stored, which
//  keeps harmful files (scripts, malware) out of the app and its database.
//
//  Checks: real PDF (starts with "%PDF-"), at most 25 MB, opens in PDFKit,
//  not password-protected, and has readable text (scanned pages don't).
//

import Foundation
import PDFKit

/// A PDF the student picked, before any material is generated.
nonisolated struct PickedPDF: Equatable, Sendable {
    let fileName: String
    let sizeBytes: Int
    let pageCount: Int
    /// A private copy in the app's temporary folder (nil when the file is too large).
    let localURL: URL?

    var isTooLarge: Bool { sizeBytes > PDFTextExtractor.maxBytes }
    var title: String { (fileName as NSString).deletingPathExtension }
    var sizeText: String { ByteCountFormatter.string(fromByteCount: Int64(sizeBytes), countStyle: .file) }
    var pagesText: String { "\(pageCount) page\(pageCount == 1 ? "" : "s")" }
}

nonisolated enum PDFTextExtractor {
    static let maxBytes = 25 * 1024 * 1024
    /// Enough text for any lesson, and safely under Firestore's 1 MB document limit.
    static let maxCharacters = 150_000

    nonisolated enum Failure: LocalizedError {
        case notPDF, unreadable, locked, noText

        var errorDescription: String? {
            switch self {
            case .notPDF:     return "That file isn't a PDF. Choose a PDF file."
            case .unreadable: return "Couldn't open this PDF. Try another file."
            case .locked:     return "This PDF is password-protected. Remove the password and try again."
            case .noText:     return "This PDF has no text to read. Scanned pages aren't supported yet."
            }
        }
    }

    /// Checks the picked file and makes a private copy of it. Runs in the background.
    static func inspect(_ url: URL) async throws -> PickedPDF {
        try await Task.detached(priority: .userInitiated) {
            try inspectNow(url)
        }.value
    }

    /// Reads the text of a checked PDF. Runs in the background.
    static func extractText(from url: URL) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            try extractNow(url)
        }.value
    }

    // MARK: - Work

    private static func inspectNow(_ url: URL) throws -> PickedPDF {
        let canAccess = url.startAccessingSecurityScopedResource()
        defer { if canAccess { url.stopAccessingSecurityScopedResource() } }

        guard url.pathExtension.lowercased() == "pdf" else { throw Failure.notPDF }

        // A real PDF starts with "%PDF-", whatever its name says.
        let handle = try FileHandle(forReadingFrom: url)
        let header = try handle.read(upToCount: 5) ?? Data()
        try? handle.close()
        guard header == Data("%PDF-".utf8) else { throw Failure.notPDF }

        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0

        // Too large: still show its name, pages and size, but don't copy it.
        if size > maxBytes {
            let pages = PDFDocument(url: url)?.pageCount ?? 0
            return PickedPDF(fileName: url.lastPathComponent, sizeBytes: size, pageCount: pages, localURL: nil)
        }

        let copy = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("pdf")
        try FileManager.default.copyItem(at: url, to: copy)

        guard let document = PDFDocument(url: copy) else { throw Failure.unreadable }
        if document.isLocked { throw Failure.locked }

        return PickedPDF(fileName: url.lastPathComponent, sizeBytes: size,
                         pageCount: document.pageCount, localURL: copy)
    }

    private static func extractNow(_ url: URL) throws -> String {
        guard let document = PDFDocument(url: url) else { throw Failure.unreadable }
        if document.isLocked { throw Failure.locked }

        var text = ""
        for index in 0..<document.pageCount {
            if let pageText = document.page(at: index)?.string {
                text += pageText + "\n\n"
            }
            if text.count > maxCharacters { break }
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 40 else { throw Failure.noText }
        return String(trimmed.prefix(maxCharacters))
    }

    /// Deletes the private copy once it's no longer needed.
    static func removeCopy(_ picked: PickedPDF?) {
        guard let url = picked?.localURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
