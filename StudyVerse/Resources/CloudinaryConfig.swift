//
//  CloudinaryConfig.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  Fill these two values in from your Cloudinary dashboard (see SETUP.md).
//  There is NO api secret in the app: uploads use an *unsigned* upload preset,
//  so never put the api secret in this file.
//

import Foundation

enum CloudinaryConfig {
    /// Dashboard -> top left, "Cloud name".
    static let cloudName = "YOUR_CLOUD_NAME"

    /// Settings -> Upload -> Upload presets -> an UNSIGNED preset.
    static let uploadPreset = "YOUR_UNSIGNED_PRESET"

    /// Folder inside your Cloudinary library.
    static let folder = "studyverse/materials"

    static var isConfigured: Bool {
        cloudName != "YOUR_CLOUD_NAME" && uploadPreset != "YOUR_UNSIGNED_PRESET"
    }
}
