//
//  StudyPlanViewModel.swift
//  StudyVerse
//
//  Branch: feature/study-plan
//  Owner: Fatima Hajeeh
//
//  Create / edit / delete the plan, generate quests, complete quests (XP + coins
//  + streak), add extra sessions. Every action reports success or failure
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
    @Published private(set) var plan: StudyPlan?
    @Published private(set) var tasks: [StudyTask] = []
    @Published var selectedDate = Calendar.current.startOfDay(for: .now)
    @Published var feedback: FeedbackMessage?
    @Published private(set) var isSaving = false
    @Published private(set) var didLevelUp = false          // hook for Maira's Level Up screen
    @Published private(set) var materials: [String] = []    // PDFs the student uploaded in Courses

    private let db = Firestore.firestore()
    private let cal = Calendar.current
    private let preview: Bool
    private var lessonListener: ListenerRegistration?
    private var isCompleting = false

    init(plan: StudyPlan? = nil, tasks: [StudyTask] = [], materials: [String] = [], preview: Bool = false) {
        self.plan = plan
        self.tasks = tasks
        self.materials = materials
        self.preview = preview
        if preview { state = plan == nil ? .empty : .active }
    }

    deinit { lessonListener?.remove() }

    private var uid: String? { Auth.auth().currentUser?.uid }
    private var userRef: DocumentReference? { uid.map { db.collection("users").document($0) } }

    // MARK: Derived values for the UI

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
    func hasTasks(on date: Date) -> Bool { tasks.contains { cal.isDate($0.date, inSameDayAs: date) } }
    var selectedTasks: [StudyTask] { tasks.filter { cal.isDate($0.date, inSameDayAs: selectedDate) } }
    var doneCount: Int { selectedTasks.filter(\.isDone).count }
    var isSelectedToday: Bool { cal.isDateInToday(selectedDate) }
    var percentComplete: Int {
        tasks.isEmpty ? 0 : Int((Double(tasks.filter(\.isDone).count) / Double(tasks.count) * 100).rounded())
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
            let planDoc = try await user.collection("studyPlan").document("current").getDocument()
            guard planDoc.exists, let loaded = try? planDoc.data(as: StudyPlan.self) else {
                plan = nil; tasks = []; state = .empty
                return
            }
            plan = loaded
            let snapshot = try await user.collection("studyTasks").order(by: "date").getDocuments()
            tasks = Self.sorted(snapshot.documents.compactMap { try? $0.data(as: StudyTask.self) })
            state = .active
        } catch {
            state = .failed("Couldn't load your study plan. Check your connection and try again.")
        }
    }

    // MARK: Study material

    /// Keeps the material picker up to date with the student's uploaded PDFs
    /// (users/{uid}/lessons), so a new upload shows up without restarting the app.
    private func listenToMaterials() {
        guard !preview, lessonListener == nil, let uid else { return }
        lessonListener = StudyCourseService.shared.listenToLessons(uid: uid) { [weak self] lessons in
            let names = lessons
                .sorted { ($0.createdAt ?? .now) > ($1.createdAt ?? .now) }    // newest first
                .map(\.fileName)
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
        isSaving = true; defer { isSaving = false }
        let newPlan = draft.makePlan()
        do {
            try await delete(tasks.compactMap(\.id), in: user)          // replace any old plan
            try await write(newPlan, to: user.collection("studyPlan").document("current"))
            let saved = try await save(QuestGenerator.generate(for: newPlan), in: user)
            plan = newPlan
            tasks = Self.sorted(saved)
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
        let kept = tasks.filter { $0.isDone || $0.isExtra || $0.date < today }
        let removable = tasks.filter { !$0.isDone && !$0.isExtra && $0.date >= today }
        let daysWithDone = Set(kept.filter { $0.isDone && !$0.isExtra }.map { cal.startOfDay(for: $0.date) })
        let fresh = QuestGenerator.generate(for: current).filter { !daysWithDone.contains(cal.startOfDay(for: $0.date)) }

        do {
            try await delete(removable.compactMap(\.id), in: user)
            try await write(current, to: user.collection("studyPlan").document("current"))
            let saved = try await save(fresh, in: user)
            plan = current
            tasks = Self.sorted(kept + saved)
            feedback = .success("Goal updated!", "Your remaining quests were adjusted.")
            refreshReminders()
            return true
        } catch {
            fail("Couldn't update your goal")
            return false
        }
    }

    func deletePlan() async {
        guard let user = userRef else { return }
        isSaving = true; defer { isSaving = false }
        do {
            try await delete(tasks.compactMap(\.id), in: user)
            try await user.collection("studyPlan").document("current").delete()
            plan = nil; tasks = []; state = .empty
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
        let task = QuestGenerator.makeTask(kind: kind, material: plan.displayMaterial,
                                           minutes: minutes, date: date, order: 99)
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
        guard let user = userRef, plan != nil else {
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
