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
    /// true until the first words of an answer arrive (shows the dots).
    private(set) var isThinking = false
    /// true until the whole answer has arrived (no new question meanwhile).
    private(set) var isAnswering = false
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
        PersonName.firstName(user.fullName)          // "Dr. Khalid Mansoor" -> "Khalid"
    }

    // MARK: - What the pet answers from

    /// The materials sent with the next question. One material: its whole text.
    /// All of them: a short version of each, so answers stay fast.
    var activeMaterials: [CompanionMaterial] {
        switch focus {
        case .source(let id):
            if let source = library.first(where: { $0.id == id }) { return [source.material] }
            return library.map(\.briefMaterial)
        case .all:
            return library.map(\.briefMaterial)
        case .automatic:
            if let screenMaterial { return [screenMaterial] }
            return library.map(\.briefMaterial)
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
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isAnswering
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
        guard !question.isEmpty, !isAnswering else { return }
        draft = ""
        let history = messages
        messages.append(CompanionMessage(sender: .user, text: question))

        // Common app questions are answered straight away, without asking Gemini.
        if let instant = instantAnswer(for: question) {
            messages.append(CompanionMessage(sender: .pet, text: instant))
            return
        }

        isThinking = true
        isAnswering = true
        defer { isThinking = false; isAnswering = false }
        if libraryLoadedAt == nil { await loadLibrary() }

        // The answer's bubble appears with the first words and fills in as Gemini writes.
        var answerIndex: Int?

        do {
            let answer = try await CompanionService.shared.reply(
                to: question, history: Array(history.dropFirst()),   // skip the greeting
                role: user.role, petName: petName, materials: activeMaterials) { [weak self] partial in
                    guard let self else { return }
                    if let index = answerIndex, self.messages.indices.contains(index) {
                        self.messages[index].text = partial
                    } else {
                        self.isThinking = false                       // the dots make way for the words
                        self.messages.append(CompanionMessage(sender: .pet, text: partial))
                        answerIndex = self.messages.count - 1
                    }
                }
            if let index = answerIndex, messages.indices.contains(index) {
                messages[index].text = answer.text            // same bubble, final text
                messages[index].isRefusal = answer.isRefusal
            } else {
                messages.append(answer)
            }
        } catch {
            let reason = (error as? LocalizedError)?.errorDescription ?? "Something went wrong."
            let oops = CompanionMessage(sender: .pet, text: "Oops, I couldn't answer that. \(reason)", isRefusal: true)
            if let index = answerIndex, messages.indices.contains(index) {
                messages[index].text = oops.text
                messages[index].isRefusal = true
            } else {
                messages.append(oops)
            }
        }
    }

    /// Ready answers for the suggested app questions (shown instantly).
    private func instantAnswer(for question: String) -> String? {
        let answers: [String: String] = user.role == .tutor ? [
            "How do I create a channel?":
                "Open the Channels tab, go into a course and tap Create Channel. Give it a name, then share its join code with your students so they can join from Chats → Channels. 🐾",
            "How do I assign a quiz?":
                "Open a material in your channel, go to the Quiz tab and generate the quiz. Then tap Assign to Channel: set the start and end time, seconds per question and hint cost, and students will see it when it opens.",
            "Can I edit the generated notes?":
                "Yes! On the Generated Material screen tap Edit, change any note, summary, card or question, then tap Save. Students see the saved version."
        ] : [
            "How do I join a channel?":
                "Go to the Chats tab and switch to Channels. Tap the + button and enter the code your tutor gave you. The channel's materials and quizzes will show up there. 🐾",
            "How do I earn coins?":
                "You earn coins by finishing study plan quests and channel quizzes (a perfect score gives extra), and you get bonus coins when you level up. Spend them in the Shop from your profile.",
            "How does the study plan work?":
                "Open the Plan tab and create a plan with a goal and a date. You get daily quests that give XP. Finish all of a day's quests for +50 bonus XP and to keep your streak going."
        ]
        return answers[question]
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
