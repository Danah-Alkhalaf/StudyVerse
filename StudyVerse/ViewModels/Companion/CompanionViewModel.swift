//
//  CompanionViewModel.swift
//  StudyVerse
//
//  Owner: Dana Alkhalaf
//
//  State for the pet companion, shared by the whole tab view
//  (MainTabView for students, TutorMainTabView for tutors):
//    • the chat with the pet (CompanionChatView)
//    • the user's materials the pet answers from (CompanionLibraryService):
//      PDFs in their channels and, for students, their own courses
//    • which of them the pet looks at: all of them, one the user picked,
//      or the material on screen (screens call .companionMaterial(...))
//    • whether the app tour is showing (AppTourOverlay)
//

import Foundation
import Observation

@Observable
final class CompanionViewModel {
    /// Which materials the next question is about.
    enum Focus: Equatable {
        case automatic            // the material on screen, otherwise all of them
        case all
        case source(String)       // CompanionSource.id
    }

    let user: UserModel
    private(set) var pet: PetConfig

    // Chat
    private(set) var messages: [CompanionMessage] = []
    var draft = ""
    private(set) var isThinking = false
    var isChatOpen = false

    // Materials
    private(set) var library: [CompanionSource] = []
    private(set) var isLoadingLibrary = false
    private(set) var libraryError: String?
    @ObservationIgnored private var libraryLoadedAt: Date?
    var focus: Focus = .automatic
    /// The material the user is looking at (set by .companionMaterial).
    private(set) var screenMaterial: CompanionMaterial?

    // Tour
    var isTourShowing = false

    init(user: UserModel) {
        self.user = user
        self.pet = user.pet
        messages = [CompanionMessage(sender: .pet, text: greeting)]
    }

    var petName: String {
        let name = pet.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty || name == "Pet" ? "Buddy" : name
    }

    var firstName: String {
        user.fullName.split(separator: " ").first.map(String.init) ?? user.fullName
    }

    // MARK: - What the pet answers from

    /// The materials sent with the next question.
    var activeMaterials: [CompanionMaterial] {
        switch focus {
        case .source(let id):
            if let source = library.first(where: { $0.id == id }) { return [source.material] }
            return library.map(\.material)
        case .all:
            return library.map(\.material)
        case .automatic:
            if let screenMaterial { return [screenMaterial] }
            return library.map(\.material)
        }
    }

    /// Shown at the top of the chat: what the pet is looking at.
    var focusTitle: String {
        switch focus {
        case .source(let id):
            return library.first(where: { $0.id == id })?.title ?? "All my materials"
        case .all:
            return "All my materials (\(library.count))"
        case .automatic:
            if let screenMaterial { return screenMaterial.title }
            return library.isEmpty ? "No materials yet" : "All my materials (\(library.count))"
        }
    }

    /// Materials grouped by channel or course, for the picker.
    var libraryGroups: [(name: String, sources: [CompanionSource])] {
        var order: [String] = []
        var groups: [String: [CompanionSource]] = [:]
        for source in library {
            if groups[source.group] == nil { order.append(source.group) }
            groups[source.group, default: []].append(source)
        }
        return order.map { ($0, groups[$0] ?? []) }
    }

    func isFocused(on source: CompanionSource) -> Bool {
        focus == .source(source.id)
    }

    var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isThinking
    }

    var suggestions: [String] {
        let materials = activeMaterials
        if materials.count == 1, let only = materials.first {
            return ["Explain \"\(only.title)\" simply",
                    "What are the key ideas?",
                    "Quiz me with 3 questions"]
        }
        if !materials.isEmpty {
            return user.role == .tutor
                ? ["What topics do my materials cover?", "Which material explains \(materials[0].title)?",
                   "How do I assign a quiz?"]
                : ["What topics do my materials cover?", "Quiz me on my materials",
                   "How do I join a channel?"]
        }
        return user.role == .tutor
            ? ["How do I create a channel?", "How do I assign a quiz?", "Can I edit the generated notes?"]
            : ["How do I join a channel?", "How do I earn coins?", "How does the study plan work?"]
    }

    private var greeting: String {
        user.role == .tutor
            ? "Hi \(firstName)! I'm \(petName) 🐾 Ask me how anything in StudyVerse works, or about the PDFs in your channels."
            : "Hi \(firstName)! I'm \(petName), your study buddy 🐾 Ask me how StudyVerse works, or about the PDFs in your channels and courses."
    }

    // MARK: - Loading the materials

    /// Reads the user's channel and course materials (again after 2 minutes, or when forced).
    func loadLibrary(force: Bool = false) async {
        if !force, let loadedAt = libraryLoadedAt, Date().timeIntervalSince(loadedAt) < 120 { return }
        guard !isLoadingLibrary else { return }
        isLoadingLibrary = true
        defer { isLoadingLibrary = false }
        do {
            library = try await CompanionLibraryService.shared.load(for: user)
            libraryError = nil
            libraryLoadedAt = Date()
            // A picked material that was deleted: go back to automatic.
            if case .source(let id) = focus, !library.contains(where: { $0.id == id }) { focus = .automatic }
        } catch {
            libraryError = "Couldn't load your materials. Check your connection."
            print("❌ Companion library:", error.localizedDescription)
        }
    }

    // MARK: - Chat

    func send(_ text: String? = nil) async {
        let question = (text ?? draft).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isThinking else { return }
        draft = ""
        let history = messages
        messages.append(CompanionMessage(sender: .user, text: question))
        isThinking = true
        defer { isThinking = false }

        if libraryLoadedAt == nil { await loadLibrary() }

        do {
            let answer = try await CompanionService.shared.reply(
                to: question, history: Array(history.dropFirst()),   // skip the greeting
                role: user.role, petName: petName, materials: activeMaterials)
            messages.append(answer)
        } catch {
            let reason = (error as? LocalizedError)?.errorDescription ?? "Something went wrong."
            messages.append(CompanionMessage(sender: .pet, text: "Oops, I couldn't answer that. \(reason)",
                                             isRefusal: true))
        }
    }

    func clearChat() {
        messages = [CompanionMessage(sender: .pet, text: greeting)]
    }

    func setScreenMaterial(_ material: CompanionMaterial?) {
        // Opening a new material: the pet looks at it first.
        if let material, material != screenMaterial { focus = .automatic }
        screenMaterial = material
    }

    // MARK: - Pet

    /// Picks up a renamed or re-dressed pet when the chat opens.
    func refreshPet() async {
        guard let fresh = try? await AuthenticationService.shared.fetchCurrentUser() else { return }
        pet = fresh.pet
    }

    // MARK: - Tour

    private var tourKey: String { "studyverse.tourSeen.\(user.id ?? "unknown")" }

    /// Shows the tour the first time this user opens the app on this phone.
    func showTourIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: tourKey) else { return }
        isTourShowing = true
    }

    func finishTour() {
        UserDefaults.standard.set(true, forKey: tourKey)
        isTourShowing = false
    }

    func replayTour() {
        isChatOpen = false
        isTourShowing = true
    }
}
