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
    @Published var materials: [String] = []                 // TODO: connect to Dana's materials

    private let db = Firestore.firestore()
    private let cal = Calendar.current
    private let preview: Bool

    init(plan: StudyPlan? = nil, tasks: [StudyTask] = [], materials: [String] = [], preview: Bool = false) {
        self.plan = plan
        self.tasks = tasks
        self.materials = materials
        self.preview = preview
        if preview { state = plan == nil ? .empty : .active }
    }

    private var uid: String? { Auth.auth().currentUser?.uid }
    private var userRef: DocumentReference? { uid.map { db.collection("users").document($0) } }

    // MARK: Derived values for the UI

    var weekDates: [Date] {
        let today = cal.startOfDay(for: .now)
        let weekday = (cal.component(.weekday, from: today) + 5) % 7
        let monday = cal.date(byAdding: .day, value: -weekday, to: today)!
        return (0..<7).map { cal.date(byAdding: .day, value: $0, to: monday)! }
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

    func load() async {
        guard !preview else { return }
        guard let user = userRef else { state = .failed("Please sign in again."); return }
        state = .loading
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
            return true
        } catch {
            fail("Couldn't create your plan")
            return false
        }
    }

    /// Keeps finished quests and past days; regenerates the quests that are still to do.
    func updatePlan(_ draft: PlanDraft) async -> Bool {
        guard let user = userRef, var current = plan, draft.isValid else { return false }
        isSaving = true; defer { isSaving = false }

        current.goalName = draft.trimmedName
        current.goalDate = cal.startOfDay(for: draft.goalDate)
        current.materialName = draft.materialName
        current.studyDaysPerWeek = draft.studyDaysPerWeek
        current.minutesPerDay = draft.minutesPerDay

        let today = cal.startOfDay(for: .now)
        let kept = tasks.filter { $0.isDone || $0.date < today }
        let removable = tasks.filter { !$0.isDone && $0.date >= today }
        let daysWithDone = Set(kept.filter(\.isDone).map { cal.startOfDay(for: $0.date) })
        let fresh = QuestGenerator.generate(for: current).filter { !daysWithDone.contains(cal.startOfDay(for: $0.date)) }

        do {
            try await delete(removable.compactMap(\.id), in: user)
            try await write(current, to: user.collection("studyPlan").document("current"))
            let saved = try await save(fresh, in: user)
            plan = current
            tasks = Self.sorted(kept + saved)
            feedback = .success("Goal updated!", "Your remaining quests were adjusted.")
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
        } catch {
            fail("Couldn't delete the plan")
        }
    }

    // MARK: Quests

    /// Completed quests stay completed (so XP can't be farmed by un-checking).
    func complete(_ task: StudyTask) async {
        guard !task.isDone, let uid, let user = userRef,
              let id = task.id, let index = tasks.firstIndex(where: { $0.id == id }) else { return }

        guard cal.startOfDay(for: task.date) <= cal.startOfDay(for: .now) else {
            feedback = FeedbackMessage(kind: .info, title: "Not yet", subtitle: "You can complete this quest on its day.")
            return
        }
        do {
            try await user.collection("studyTasks").document(id).updateData(["isDone": true])
            tasks[index].isDone = true

            var leveled = try await award(xp: task.xpReward, coins: CoinSource.studyPlanTaskDone.defaultAmount,
                                          note: task.title, uid: uid)
            var message = FeedbackMessage.success("Quest completed!", "+\(task.xpReward) XP")

            let sameDay = tasks.filter { cal.isDate($0.date, inSameDayAs: task.date) }
            if sameDay.count > 1, sameDay.allSatisfy(\.isDone) {
                let bonus = try await award(xp: 50, coins: 0, note: "All quests done bonus", uid: uid)
                leveled = leveled || bonus
                message = .success("All quests done!", "+\(task.xpReward + 50) XP including the bonus")
            }
            if leveled { didLevelUp = true }
            feedback = message
        } catch {
            fail("Couldn't save your progress")
        }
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
            feedback = .success("Session added", "\(kind.title) on \(date.formatted(.dateTime.weekday(.wide)))")
            return true
        } catch {
            fail("Couldn't add the session")
            return false
        }
    }

    /// Used by the reminder screen's "Add to Study Plan" sheet.
    /// Adds the quiz on the chosen day (it must be on or before the due date)
    /// and, if wanted, a 20 minute flashcard revision the day before.
    func addQuizToPlan(title: String, dueDate: Date, minutes: Int,
                       weekdayIndex: Int, addRevision: Bool) async -> Bool {
        if plan == nil && !preview { await load() }
        guard let user = userRef, let plan else {
            feedback = .error("Create a study plan first", "Your quiz needs a plan to be added to.")
            return false
        }
        isSaving = true; defer { isSaving = false }

        let today = cal.startOfDay(for: .now)
        let todayIndex = (cal.component(.weekday, from: today) + 5) % 7
        let day = cal.date(byAdding: .day, value: (weekdayIndex - todayIndex + 7) % 7, to: today)!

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
            _ = plan
            feedback = .success("Quiz added to your plan!",
                                "\(title) · \(dueDate.formatted(.dateTime.weekday(.wide).hour().minute()))")
            return true
        } catch {
            fail("Couldn't add the quiz to your plan")
            return false
        }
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

    /// XP, coins, streak and leaderboard are all handled by XPService. Returns true if the student leveled up.
    private func award(xp: Int, coins: Int, note: String, uid: String) async throws -> Bool {
        let gain = try await XPService.shared.award(.studyPlanTaskDone, xp: xp, coins: coins, note: note)
        return gain.didLevelUp
    }
}
