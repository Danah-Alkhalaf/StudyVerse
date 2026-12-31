//
//  GeminiConfig.swift
//  StudyVerse
//
//  Settings for the Gemini API (used by AIService).
//
//  SETUP (once):
//   1. Get a key at https://aistudio.google.com/apikey
//   2. In Xcode: File > New > File > Property List, name it "Secrets.plist",
//      save it inside the StudyVerse app folder (next to GoogleService-Info.plist).
//   3. Add one row:  Key = GEMINI_API_KEY   Type = String   Value = <your key>
//   4. Add "Secrets.plist" to .gitignore so the key is never pushed to GitHub.
//
//  The key can also come from Info.plist (key GEMINI_API_KEY) if you prefer an
//  .xcconfig file. Secrets.plist wins when both exist.
//

import Foundation

nonisolated enum GeminiConfig {
    /// Stable Flash model with structured (JSON) output. Change here if Google
    /// retires it: https://ai.google.dev/gemini-api/docs/models
    static let model = "gemini-3.5-flash"

    static let baseURL = "https://generativelanguage.googleapis.com/v1beta/models"

    /// Faster, lighter model for the simpler parts (summary and flashcards).
    /// If the key can't use it, AIService falls back to `model` by itself.
    static let fastModel = "gemini-3.5-flash-lite"
    /// How much Gemini "thinks" before answering when it makes study material.
    /// Notes, summaries, flashcards and quizzes don't need deep reasoning, and
    /// "low" makes each part several times faster than the default. If the
    /// model rejects the setting, AIService resends without it.
    static let generationThinking = "low"
    /// Seconds before a single request gives up. Generating a quiz from a long
    /// chapter can take a while.
    static let timeout: TimeInterval = 180

    /// How much of the PDF text is sent to Gemini (about 30k tokens).
    static let maxInputCharacters = 120_000

    static var endpoint: URL? { endpoint(for: model) }

    static func endpoint(for model: String) -> URL? {
        URL(string: "\(baseURL)/\(model):generateContent")
    }

    /// nil when the key hasn't been set up yet.
    static var apiKey: String? {
        let fromSecrets: String? = {
            guard let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
                  let data = try? Data(contentsOf: url),
                  let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
            else { return nil }
            return plist["GEMINI_API_KEY"] as? String
        }()
        let fromInfo = Bundle.main.object(forInfoDictionaryKey: "GEMINI_API_KEY") as? String

        for candidate in [fromSecrets, fromInfo] {
            let key = candidate?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !key.isEmpty, !key.hasPrefix("$("), !key.hasPrefix("PASTE") { return key }   // placeholders don't count
        }
        return nil
    }

    static var isConfigured: Bool { apiKey != nil }
}
