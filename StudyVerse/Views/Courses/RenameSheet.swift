//
//  RenameSheet.swift
//  StudyVerse
//
//  Owner: Malak
//
//  Renames a course or a lesson (••• menu in Course detail).
//

import SwiftUI

/// What the student is renaming.
enum RenameTarget: Identifiable {
    case course(id: String, name: String)
    case lesson(id: String, name: String)

    var id: String {
        switch self {
        case .course(let id, _): return "course-\(id)"
        case .lesson(let id, _): return "lesson-\(id)"
        }
    }

    var currentName: String {
        switch self {
        case .course(_, let name), .lesson(_, let name): return name
        }
    }

    var kind: String {
        switch self {
        case .course: return "Course"
        case .lesson: return "Lesson"
        }
    }
}

struct RenameSheet: View {
    let target: RenameTarget
    var onSave: (String) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var error: String?
    @State private var isSaving = false

    init(target: RenameTarget, onSave: @escaping (String) async throws -> Void) {
        self.target = target
        self.onSave = onSave
        _name = State(initialValue: target.currentName)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: AppTheme.spacing) {
                InputField(label: "\(target.kind) name", text: $name, error: error, capitalization: .sentences)
                PrimaryButton(title: "Save", isLoading: isSaving) { save() }
                Spacer(minLength: 0)
            }
            .padding(AppTheme.screenPadding)
            .studyverseBackground()
            .navigationTitle("Rename \(target.kind)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .tint(AppTheme.primary)
        .presentationDetents([.medium])
        .onChange(of: name) { _, _ in error = nil }
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try await onSave(name)
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
