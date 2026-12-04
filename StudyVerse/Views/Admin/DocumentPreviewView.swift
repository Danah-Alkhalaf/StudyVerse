import SwiftUI
import UIKit
import PDFKit
import QuickLook
import FirebaseFirestore

// Preview of a tutor's proof document + the verification details.
// Both read tutorVerifications/{uid} on demand, so the big base64 proof is
// never kept in the admin application list.

// MARK: - Loaded verification document

struct VerificationRecord {
    var institution = ""
    var department = ""
    var staffId = ""
    var workEmail = ""
    var courses: [String] = []
    var proofFileName = ""
    var proofMimeType = ""
    var proofBase64: String?
    var proofURL: String?

    init(data: [String: Any]) {
        institution = data["institution"] as? String ?? ""
        department = data["department"] as? String ?? ""
        staffId = data["staffId"] as? String ?? ""
        workEmail = data["workEmail"] as? String ?? ""
        courses = data["courses"] as? [String] ?? []
        proofFileName = data["proofFileName"] as? String ?? ""
        proofMimeType = data["proofMimeType"] as? String ?? ""
        proofBase64 = data["proofBase64"] as? String
        proofURL = data["proofURL"] as? String
    }

    static func load(uid: String) async throws -> VerificationRecord {
        let snapshot = try await Firestore.firestore()
            .collection("tutorVerifications").document(uid).getDocument()
        return VerificationRecord(data: snapshot.data() ?? [:])
    }

    /// The proof file bytes: from base64 in the document, else downloaded from proofURL.
    func proofData() async throws -> Data {
        if let base64 = proofBase64, !base64.isEmpty,
           let data = Data(base64Encoded: base64, options: .ignoreUnknownCharacters) {
            return data
        }
        if let urlString = proofURL, let url = URL(string: urlString) {
            let (data, _) = try await URLSession.shared.data(from: url)
            return data
        }
        throw URLError(.fileDoesNotExist)
    }
}

// MARK: - Preview target

struct DocumentPreviewTarget: Identifiable {
    let id = UUID()
    let uid: String
    let fileName: String
}

// MARK: - Details section (shown in the application card)

struct VerificationDetailsSection: View {
    let uid: String
    @State private var record: VerificationRecord?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let record {
                if !record.institution.isEmpty { AdminLabeledValue("Institution", value: record.institution) }
                if !record.department.isEmpty { AdminLabeledValue("Department", value: record.department) }
                if !record.staffId.isEmpty { AdminLabeledValue("Staff ID", value: record.staffId) }
                if !record.workEmail.isEmpty { AdminLabeledValue("Work email", value: record.workEmail) }
                if !record.courses.isEmpty { AdminLabeledValue("Courses", value: record.courses.joined(separator: ", ")) }
            } else if failed {
                Text("Verification details could not be loaded.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: uid) {
            do {
                record = try await VerificationRecord.load(uid: uid)
            } catch {
                failed = true
            }
        }
    }
}

// MARK: - Preview screen

struct DocumentPreviewView: View {
    let target: DocumentPreviewTarget
    @Environment(\.dismiss) private var dismiss

    private enum Phase {
        case loading
        case image(UIImage)
        case pdf(Data)
        case file(URL)
        case failed(String)
    }

    @State private var phase: Phase = .loading
    @State private var shareURL: URL?
    @State private var rawURL: URL?

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemBackground))
                .navigationTitle(target.fileName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Close") { dismiss() }
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        if let rawURL {
                            Link(destination: rawURL) { Image(systemName: "safari") }
                        }
                        if let shareURL {
                            ShareLink(item: shareURL) { Image(systemName: "square.and.arrow.up") }
                        }
                    }
                }
        }
        .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            VStack(spacing: 12) {
                ProgressView()
                Text("Loading document...").font(.footnote).foregroundStyle(.secondary)
            }
        case .image(let image):
            ZoomableImageView(image: image)
        case .pdf(let data):
            PDFKitView(data: data)
        case .file(let url):
            QuickLookView(url: url)
        case .failed(let message):
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text(message)
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button("Try again") {
                    phase = .loading
                    Task { await load() }
                }
            }
            .padding()
        }
    }

    private func load() async {
        do {
            let record = try await VerificationRecord.load(uid: target.uid)
            if let urlString = record.proofURL, let url = URL(string: urlString) {
                rawURL = url
            }
            let data = try await record.proofData()
            let name = record.proofFileName.isEmpty ? target.fileName : record.proofFileName
            let kind = Self.kind(of: data, mime: record.proofMimeType, name: name)

            // temp file for sharing / QuickLook
            let folder = FileManager.default.temporaryDirectory
                .appendingPathComponent("proof-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let safeName = name.isEmpty ? "document" : name.replacingOccurrences(of: "/", with: "_")
            let fileURL = folder.appendingPathComponent(safeName)
            try data.write(to: fileURL)
            shareURL = fileURL

            switch kind {
            case .image:
                if let image = UIImage(data: data) {
                    phase = .image(image)
                } else {
                    phase = .file(fileURL)
                }
            case .pdf:
                phase = .pdf(data)
            case .other:
                phase = .file(fileURL)
            }
        } catch {
            phase = .failed("The document could not be loaded. Check your connection and try again.")
        }
    }

    private enum Kind { case image, pdf, other }

    private static func kind(of data: Data, mime: String, name: String) -> Kind {
        let bytes = [UInt8](data.prefix(4))
        if bytes.starts(with: [0x25, 0x50, 0x44, 0x46]) { return .pdf }
        if bytes.starts(with: [0xFF, 0xD8]) || bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return .image }
        let lowerMime = mime.lowercased()
        let ext = (name as NSString).pathExtension.lowercased()
        if lowerMime.contains("pdf") || ext == "pdf" { return .pdf }
        if lowerMime.hasPrefix("image/") || ["jpg", "jpeg", "png", "heic", "gif", "webp"].contains(ext) { return .image }
        return .other
    }
}

// MARK: - Zoomable image

private struct ZoomableImageView: View {
    let image: UIImage
    @State private var scale: CGFloat = 1
    @State private var baseScale: CGFloat = 1

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .scaleEffect(scale)
                .frame(minWidth: 0, minHeight: 0)
        }
        .gesture(
            MagnificationGesture()
                .onChanged { value in
                    scale = min(max(baseScale * value, 1), 6)
                }
                .onEnded { _ in
                    baseScale = scale
                }
        )
        .onTapGesture(count: 2) {
            withAnimation {
                scale = scale > 1 ? 1 : 2.5
                baseScale = scale
            }
        }
    }
}

// MARK: - PDFKit

private struct PDFKitView: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(data: data)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {}
}

// MARK: - QuickLook

private struct QuickLookView: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}
