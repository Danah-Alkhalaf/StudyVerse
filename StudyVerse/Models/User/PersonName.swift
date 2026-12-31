//
//  PersonName.swift
//  StudyVerse
//
//  Names can start with a title ("Dr. Khalid Mansoor"). Greetings and initials
//  should skip it: "Hi Khalid!" and "KM", not "Hi Dr.!" and "DK".
//

import Foundation

nonisolated enum PersonName {
    /// Titles that are skipped (compared without the dot, any case).
    static let titles: Set<String> = ["dr", "mr", "mrs", "ms", "miss", "prof", "professor", "eng", "sir"]

    /// "Dr. Khalid Mansoor" -> "Khalid Mansoor". A name that is only a title stays as it is.
    static func withoutTitle(_ name: String) -> String {
        let words = name.split(separator: " ")
        guard words.count > 1,
              let first = words.first,
              titles.contains(first.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")))
        else { return name }
        return words.dropFirst().joined(separator: " ")
    }

    /// "Dr. Khalid Mansoor" -> "Khalid"
    static func firstName(_ name: String) -> String {
        withoutTitle(name).split(separator: " ").first.map(String.init) ?? name
    }
}
