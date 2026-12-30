//
//  StudyPlanViewModel.swift
//  StudyVerse
//
//  Branch: feature/study-plan
//  Owner: Fatima Hajeeh
//
//  Create / edit / delete the plan, generate quests, complete quests (XP + coins
//  + streak), add extra sessions, move missed quests, up to 3 plans. Every action reports success or failure
//  through `feedback` (shown by .feedbackBanner).
//
//  TODO (28 Nov, XP calculation logic): move `award(...)` into an XPService.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import Combine

extension Notification.Name {
    /// Posted when a quest is added from outside the Plan tab.
    static let studyPlanChanged = Notification.Name("studyPlanChanged")
}

@MainActor
final class StudyPlanViewModel: ObservableObject {
    enum State: Equatable { case loading, empty, active, failed(String) }

    @Published private(set) var state: State = .loading
    @Published private(set) var plans: [StudyPlan] = []     // oldest first, up to StudyPlan.maxPlans
    @Published private(set) var plan: StudyPlan?            // the one on screen
    @Published private(set) var tasks: [StudyTask] = []     // the quests of every plan
    @Published var selectedDate = Calendar.current.startOfDay(for: .now)
    @Published var feedback: FeedbackMessage?
    @Published private(set) var isSaving = false
    @Published private(set) var didLevelUp = false          // hook for Maira's Level Up screen
    @Published private(set) var materials: [String] = []    // PDFs the student uploaded in Courses
    @Published private(set) var lessons: [LessonModel] = []  // what was made from them (Malak's Courses)

    private let db = Firestore.firestore()
    private let cal = Calendar.current
    private let preview: Bool
    private var lessonListener: ListenerRegistration?
    private var isCompleting = false

    init(plan: StudyPlan? = nil, tasks: [StudyTask] = [], materials: [String] = [], preview: Bool = false) {
        self.plan = plan
        self.plans = plan.map { [$0] } ?? []
        self.tasks = tasks
        self.materials = materials
        self.preview = preview
        if preview { state = plan == nil ? .empty : .active }
    }

    deinit { lessonListener?.remove() }

    private var uid: String? { Auth.auth().currentUser?.uid }
    private var userRef: DocumentReference? { uid.map { db.collection("users").document($0) } }

    // MARK: Derived values for the UI

    var canAddPlan: Bool { plans.count < StudyPlan.maxPlans }

    /// Shows another plan.
    func select(_ other: StudyPlan) {
        plan = other
        selectedDate = cal.startOfDay(for: .now)
    }

    /// The quests of the plan on screen.
    var planTasks: [StudyTask] {
        guard let plan else { return [] }
        return tasks.filter { plan.owns($0) }
    }

    /// Monday to Sunday of the week that holds the selected day.
    var weekDates: [Date] {
        let day = cal.startOfDay(for: selectedDate)
        let weekday = (cal.component(.weekday, from: day) + 5) % 7
        let monday = cal.date(byAdding: .day, value: -weekday, to: day)!
        return (0..<7).map { cal.date(byAdding: .day, value: $0, to: monday)! }
    }
    /// Previous / next week (-1 or +1), same weekday.
    func moveWeek(by weeks: Int) {
        selectedDate = cal.date(byAdding: .day, value: weeks * 7, to: cal.startOfDay(for: selectedDate)) ?? selectedDate
    }
    func hasTasks(on date: Date) -> Bool { planTasks.contains { cal.isDate($0.date, inSameDayAs: date) } }
    var selectedTasks: [StudyTask] { planTasks.filter { cal.isDate($0.date, inSameDayAs: selectedDate) } }
    var doneCount: Int { selectedTasks.filter(\.isDone).count }
    var isSelectedToday: Bool { cal.isDateInToday(selectedDate) }
    var percentComplete: Int {
        let list = planTasks
        guard !list.isEmpty else { return 0 }
        return Int((Double(list.filter(\.isDone).count) / Double(list.count) * 100).rounded())
    }

    private static func sorted(_ list: [StudyTask]) -> [StudyTask] {
        list.sorted { ($0.date, $0.order) < ($1.date, $1.order) }
    }
    private func fail(_ title: String) {
        feedback = .error(title, "Check your connection and try again.")
    }

    // MARK: Load

    func load(showSpinner: Bool = true) async {
        guard !preview else { return }
        guard let user = userRef else { state = .failed("Please sign in again."); return }
        listenToMaterials()
        if showSpinner { state = .loading }
        do {
            let planDocs = try await user.collection("studyPlan").getDocuments()
            let loaded = planDocs.documents.compactMap { try? $0.data(as: StudyPlan.self) }
                .sorted { $0.createdAt < $1.createdAt }
            guard !loaded.isEmpty else {
                plans = []; plan = nil; tasks = []; state = .empty
                return
            }
            plans = loaded
            plan = loaded.first { $0.key == plan?.key } ?? loaded.first      // stay on the same plan
            let snapshot = try await user.collection("studyTasks").order(by: "date").getDocuments()
            tasks = Self.sorted(snapshot.documents.compactMap { try? $0.data(as: StudyTask.self) })
            state = .active
            await moveMissedQuests()
            await tickFinishedQuiz()
        } catch {
            state = .failed("Couldn't load your study plan. Check your connection and try again.")
        }
    }

    // MARK: Missed quests

    /// Moves quests from past days that weren't finished to the next study days, one day's worth
    /// at a time, so they don't all land on today. Quests that no longer fit before the goal stay missed.
    private func moveMissedQuests() async {
        guard let user = userRef else { return }
        let today = cal.startOfDay(for: .now)
        var moved: [(id: String, date: Date)] = []

        for plan in plans {
            let missed = tasks.filter { plan.owns($0) && !$0.isDone && !$0.isExtra && $0.date < today }
            let last = cal.startOfDay(for: plan.goalDate)
            guard !missed.isEmpty, last >= today else { continue }

            var studyDays: [Date] = []
            var day = today
            while day <= last && studyDays.count * plan.questsPerDay < missed.count {
                if QuestGenerator.isStudyDay(day, daysPerWeek: plan.studyDaysPerWeek) { studyDays.append(day) }
                guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
            for (index, quest) in missed.enumerated() {
                let slot = index / plan.questsPerDay
                guard slot < studyDays.count, let id = quest.id else { continue }
                moved.append((id: id, date: studyDays[slot]))
            }
        }
        guard !moved.isEmpty else { return }

        do {
            let collection = user.collection("studyTasks")
            for start in stride(from: 0, to: moved.count, by: 400) {
                let batch = db.batch()
                for item in moved[start..<min(start + 400, moved.count)] {
                    batch.updateData(["date": Timestamp(date: item.date)], forDocument: collection.document(item.id))
                }
                try await batch.commit()
            }
            var list = tasks
            for item in moved {
                if let index = list.firstIndex(where: { $0.id == item.id }) { list[index].date = item.date }
            }
            tasks = Self.sorted(list)
            feedback = FeedbackMessage(kind: .info, title: "Missed quests moved",
                                       subtitle: "\(moved.count) \(moved.count == 1 ? "quest" : "quests") moved to your next study days.")
            refreshReminders()
        } catch {
            print("❌ Couldn't move missed quests:", error.localizedDescription)     // tried again on the next load
        }
    }

    // MARK: Study material

    /// The lesson a quest is about: the newest one made from its plan's PDF.
    func lesson(for task: StudyTask) -> LessonModel? {
        guard let owner = plans.first(where: { $0.owns(task) }) else { return nil }
        return lessons
            .filter { $0.fileName == owner.materialName }
            .max { ($0.createdAt ?? .now) < ($1.createdAt ?? .now) }
    }

    /// Saves what the student did in a quest, so the lesson in Courses shows it too.
    func saveProgress(of lesson: LessonModel, _ change: (inout LessonProgress) -> Void) {
        guard !preview, let uid, let id = lesson.id else { return }
        var progress = lesson.progress
        change(&progress)
        guard progress != lesson.progress else { return }
        let saved = progress
        Task { try? await StudyCourseService.shared.updateProgress(saved, lessonId: id, uid: uid) }
    }

    /// Ticks today's "Take a practice quiz" session once the student finished a quiz
    /// on the plan's material today. At most one a day.
    private func tickFinishedQuiz() async {
        let today = tasks.filter { $0.kind == .quiz && $0.order == 99 && cal.isDateInToday($0.date) }
        guard !today.contains(where: \.isDone), let quest = today.first,
              let owner = plans.first(where: { $0.owns(quest) }) else { return }
        let finished = lessons.contains {
            guard $0.fileName == owner.materialName, let attempt = $0.progress.lastAttempt else { return false }
            return cal.isDateInToday(attempt.finishedAt)
        }
        if finished { await complete(quest) }
    }

    /// Keeps the material picker up to date with the student's uploaded PDFs
    /// (users/{uid}/lessons), so a new upload shows up without restarting the app.
    private func listenToMaterials() {
        guard !preview, lessonListener == nil, let uid else { return }
        lessonListener = StudyCourseService.shared.listenToLessons(uid: uid) { [weak self] lessons in
            let names = lessons
                .sorted { ($0.createdAt ?? .now) > ($1.createdAt ?? .now) }    // newest first
                .map(\.fileName)
            self?.lessons = lessons
            Task { [weak self] in await self?.tickFinishedQuiz() }
            var seen = Set<String>()
            self?.materials = names.filter { !$0.isEmpty && seen.insert($0).inserted }
        } onError: { [weak self] _ in
            self?.lessonListener?.remove()
            self?.lessonListener = nil                                        // try again on the next load
            self?.fail("Couldn't load your study materials")
        }
    }

    // MARK: Create / edit / delete

    func createPlan(_ draft: PlanDraft) async -> Bool {
        guard let user = userRef, draft.isValid else { return false }
        guard canAddPlan else {
            feedback = .error("You already have \(StudyPlan.maxPlans) plans", "Delete one before you create another.")
            return false
        }
        isSaving = true; defer { isSaving = false }
        var newPlan = draft.makePlan()
        newPlan.id = plans.contains { $0.key == StudyPlan.firstID } ? UUID().uuidString : StudyPlan.firstID
        do {
            try await write(newPlan, to: user.collection("studyPlan").document(newPlan.key))
            let saved = try await save(QuestGenerator.generate(for: newPlan), in: user)
            plans.append(newPlan)
            plan = newPlan
            tasks = Self.sorted(tasks + saved)
            selectedDate = cal.startOfDay(for: .now)
            state = .active
            feedback = .success("Plan created!", draft.previewText)
            refreshReminders()
            return true
        } catch {
            fail("Couldn't create your plan")
            return false
        }
    }

    /// Keeps finished quests, past days, and sessions or quizzes the student added; regenerates the quests that are still to do.
    func updatePlan(_ draft: PlanDraft) async -> Bool {
        guard let user = userRef, var current = plan, draft.isValid else { return false }
        isSaving = true; defer { isSaving = false }

        current.goalName = draft.trimmedName
        current.goalDate = cal.startOfDay(for: draft.goalDate)
        current.materialName = draft.materialName
        current.studyDaysPerWeek = draft.studyDaysPerWeek
        current.minutesPerDay = draft.minutesPerDay

        let today = cal.startOfDay(for: .now)
        let mine = planTasks
        let others = tasks.filter { !current.owns($0) }          // the other plans don't change
        let kept = mine.filter { $0.isDone || $0.isExtra || $0.date < today }
        let removable = mine.filter { !$0.isDone && !$0.isExtra && $0.date >= today }
        let daysWithDone = Set(kept.filter { $0.isDone && !$0.isExtra }.map { cal.startOfDay(for: $0.date) })
        let fresh = QuestGenerator.generate(for: current).filter { !daysWithDone.contains(cal.startOfDay(for: $0.date)) }

        do {
            try await delete(removable.compactMap(\.id), in: user)
            try await write(current, to: user.collection("studyPlan").document(current.key))
            let saved = try await save(fresh, in: user)
            if let index = plans.firstIndex(where: { $0.key == current.key }) { plans[index] = current }
            plan = current
            tasks = Self.sorted(others + kept + saved)
            feedback = .success("Goal updated!", "Your remaining quests were adjusted.")
            refreshReminders()
            return true
        } catch {
            fail("Couldn't update your goal")
            return false
        }
    }

    func deletePlan() async {
        guard let user = userRef, let old = plan else { return }
        isSaving = true; defer { isSaving = false }
        do {
            try await delete(planTasks.compactMap(\.id), in: user)
            try await user.collection("studyPlan").document(old.key).delete()
            tasks.removeAll { old.owns($0) }
            plans.removeAll { $0.key == old.key }
            plan = plans.first
            if plans.isEmpty { state = .empty }
            feedback = .success("Plan deleted", "You can create a new one anytime.")
            refreshReminders()
        } catch {
            fail("Couldn't delete the plan")
        }
    }

    // MARK: Quests

    /// Completed quests stay completed (so XP can't be farmed by un-checking).
    /// One at a time, so a fast double tap can't reward the same quest twice.
    func complete(_ task: StudyTask) async {
        guard !task.isDone, !isCompleting, let user = userRef, let id = task.id else { return }

        guard cal.startOfDay(for: task.date) <= cal.startOfDay(for: .now) else {
            feedback = FeedbackMessage(kind: .info, title: "Not yet", subtitle: "You can complete this quest on its day.")
            return
        }
        isCompleting = true; defer { isCompleting = false }

        // The +50 bonus counts the plan's own quests only, so adding extra
        // sessions to a finished day can't pay it again.
        let others = tasks.filter { $0.id != id && !$0.isExtra && cal.isDate($0.date, inSameDayAs: task.date) }
        let finishesDay = !task.isExtra && others.allSatisfy(\.isDone)
        let xp = task.xpReward + (finishesDay ? 50 : 0)
        do {
            let gain = try await XPService.shared.award(
                .studyPlanTaskDone, xp: xp, coins: CoinSource.studyPlanTaskDone.defaultAmount,
                note: task.title, minutes: task.minutes,
                completing: user.collection("studyTasks").document(id))
            markDone(id)
            feedback = finishesDay
                ? FeedbackMessage.success("Daily quests done!", "+\(xp) XP including the bonus")
                : FeedbackMessage.success("Quest completed!", "+\(xp) XP")
            if gain.didLevelUp { didLevelUp = true }
        } catch XPServiceError.alreadyDone {
            markDone(id)
        } catch {
            fail("Couldn't save your progress")
        }
    }

    private func markDone(_ id: String) {
        if let index = tasks.firstIndex(where: { $0.id == id }) { tasks[index].isDone = true }
    }

    func addSession(kind: StudyTaskKind, weekdayIndex: Int, minutes: Int) async -> Bool {
        guard let user = userRef, let plan else { return false }
        isSaving = true; defer { isSaving = false }

        let today = cal.startOfDay(for: .now)
        let todayIndex = (cal.component(.weekday, from: today) + 5) % 7
        let date = cal.date(byAdding: .day, value: (weekdayIndex - todayIndex + 7) % 7, to: today)!

        guard date <= cal.startOfDay(for: plan.goalDate) else {
            feedback = .error("That day is after your goal date", "Pick an earlier day or change your goal date.")
            return false
        }
        var task = QuestGenerator.makeTask(kind: kind, material: plan.displayMaterial,
                                           minutes: minutes, date: date, order: 99)
        task.planID = plan.key
        do {
            let saved = try await save([task], in: user)
            tasks = Self.sorted(tasks + saved)
            selectedDate = date          // show the day it was added to (it can be next week)
            refreshReminders()
            feedback = .success("Session added", "\(kind.title) on \(date.formatted(.dateTime.weekday(.wide)))")
            return true
        } catch {
            fail("Couldn't add the session")
            return false
        }
    }

    /// Used by the reminder screen's "Add to Study Plan" sheet.
    /// Adds the quiz once, on the chosen day (it must be on or before the due date)
    /// and, if wanted, a 20 minute flashcard revision the day before.
    func addQuizToPlan(title: String, dueDate: Date, minutes: Int,
                       on chosenDay: Date, addRevision: Bool) async -> Bool {
        if plan == nil && !preview { await load() }
        guard let user = userRef, let plan else {
            feedback = .error("Create a study plan first", "Your quiz needs a plan to be added to.")
            return false
        }
        isSaving = true; defer { isSaving = false }

        guard !tasks.contains(where: { $0.kind == .quiz && $0.isExtra && $0.title == title }) else {
            feedback = FeedbackMessage(kind: .info, title: "Already in your plan", subtitle: title)
            return false
        }
        let today = cal.startOfDay(for: .now)
        let day = max(cal.startOfDay(for: chosenDay), today)

        guard day <= cal.startOfDay(for: dueDate) else {
            feedback = .error("That day is after the deadline", "Pick a day on or before the due date.")
            return false
        }
        var newTasks = [StudyTask(title: title, kind: .quiz, minutes: minutes, xpReward: 40, date: day, order: 50)]
        if addRevision, let before = cal.date(byAdding: .day, value: -1, to: day), before >= today {
            newTasks.append(StudyTask(title: "Revise \(title) flashcards", kind: .flashcards, minutes: 20,
                                      xpReward: 30, date: before, order: 40))
        }
        for index in newTasks.indices { newTasks[index].planID = plan.key }
        do {
            let saved = try await save(newTasks, in: user)
            tasks = Self.sorted(tasks + saved)
            refreshReminders()
            NotificationCenter.default.post(name: .studyPlanChanged, object: nil)
            feedback = .success("Quiz added to your plan!",
                                "\(title) · \(dueDate.formatted(.dateTime.weekday(.wide).hour().minute()))")
            return true
        } catch {
            fail("Couldn't add the quiz to your plan")
            return false
        }
    }

    /// The daily reminder only fires on days with unfinished quests, so rebuild it when they change.
    private func refreshReminders() {
        Task { await NotificationService.shared.refreshReminders() }
    }

    // MARK: Firestore helpers

    private func write<T: Encodable>(_ value: T, to ref: DocumentReference) async throws {
        try await ref.setData(Firestore.Encoder().encode(value))
    }

    private func save(_ newTasks: [StudyTask], in user: DocumentReference) async throws -> [StudyTask] {
        let collection = user.collection("studyTasks")
        var saved: [StudyTask] = []
        for start in stride(from: 0, to: newTasks.count, by: 400) {          // batches are limited to 500
            let batch = db.batch()
            for var task in newTasks[start..<min(start + 400, newTasks.count)] {
                let ref = collection.document()
                try batch.setData(Firestore.Encoder().encode(task), forDocument: ref)
                task.id = ref.documentID
                saved.append(task)
            }
            try await batch.commit()
        }
        return saved
    }

    private func delete(_ ids: [String], in user: DocumentReference) async throws {
        let collection = user.collection("studyTasks")
        for start in stride(from: 0, to: ids.count, by: 400) {
            let batch = db.batch()
            ids[start..<min(start + 400, ids.count)].forEach { batch.deleteDocument(collection.document($0)) }
            try await batch.commit()
        }
    }
}
