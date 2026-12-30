//
//  StudyPlan.swift
//  StudyVerse
//
//  Branch: feature/study-plan
//  Owner: Fatima Hajeeh
//
//  Firestore: users/{uid}/studyPlan/current   (the goal)
//             users/{uid}/studyTasks/{id}     (the daily quests, see StudyTask)
//

import Foundation
import FirebaseFirestore
import Combine

// MARK: - Plan (the goal)

struct StudyPlan: Identifiable, Codable, Equatable {
    @DocumentID var id: String?
    var goalName: String
    var goalDate: Date
    var materialName: String
    var studyDaysPerWeek: Int
    var minutesPerDay: Int
    var createdAt: Date = Date()

    var daysLeft: Int {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: goalDate)).day ?? 0
        return max(days, 0)
    }
    var daysLeftText: String { daysLeft == 1 ? "1 day left" : "\(daysLeft) days left" }

    /// "Chapter 3 notes.pdf" -> "Chapter 3 notes"
    var displayMaterial: String { (materialName as NSString).deletingPathExtension }

    /// About 10 minutes per quest.
    var questsPerDay: Int { max(minutesPerDay / 10, 1) }
}

// MARK: - Draft (what the Create / Edit form edits)

struct PlanDraft: Equatable {
    var materialName: String = ""
    var goalName: String = ""
    var goalDate: Date = Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now
    var studyDaysPerWeek: Int = 5
    var minutesPerDay: Int = 30

    var trimmedName: String { goalName.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Goal date must be tomorrow or later.
    var isDateValid: Bool {
        let cal = Calendar.current
        return cal.startOfDay(for: goalDate) > cal.startOfDay(for: .now)
    }
    var isValid: Bool { !materialName.isEmpty && !trimmedName.isEmpty && isDateValid }

    var daysUntilGoal: Int {
        let cal = Calendar.current
        return max(cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: goalDate)).day ?? 0, 0)
    }
    var questsPerDay: Int { max(minutesPerDay / 10, 1) }

    var previewText: String {
        "\(daysUntilGoal) \(daysUntilGoal == 1 ? "day" : "days") · about \(questsPerDay) \(questsPerDay == 1 ? "quest" : "quests") per day"
    }

    func makePlan() -> StudyPlan {
        StudyPlan(goalName: trimmedName,
                  goalDate: Calendar.current.startOfDay(for: goalDate),
                  materialName: materialName,
                  studyDaysPerWeek: studyDaysPerWeek,
                  minutesPerDay: minutesPerDay)
    }
}

extension PlanDraft {
    init(plan: StudyPlan) {
        self.init(materialName: plan.materialName, goalName: plan.goalName, goalDate: plan.goalDate,
                  studyDaysPerWeek: plan.studyDaysPerWeek, minutesPerDay: plan.minutesPerDay)
    }
}

// MARK: - Quest generator

enum QuestGenerator {
    private static let rotation: [StudyTaskKind] = [.summary, .flashcards, .mistakes]

    static func makeTask(kind: StudyTaskKind, material: String, minutes: Int, date: Date, order: Int) -> StudyTask {
        let title: String
        let xp: Int
        switch kind {
        case .summary:    title = "Read \(material) summary"; xp = 20
        case .flashcards: title = "Review 10 flashcards";     xp = 30
        case .mistakes:   title = "Redo 6 mistakes";          xp = 20
        case .quiz:       title = "Take a practice quiz";     xp = 40
        case .groupQuiz:  title = "Play a group quiz";        xp = 50
        }
        return StudyTask(title: title, kind: kind, minutes: minutes, xpReward: xp, date: date, order: order)
    }

    /// Spreads quests evenly over the study days of each week until the goal date.
    static func generate(for plan: StudyPlan, from start: Date = .now) -> [StudyTask] {
        let cal = Calendar.current
        let first = cal.startOfDay(for: start)
        let last = cal.startOfDay(for: plan.goalDate)
        guard last >= first else { return [] }

        let span = min(cal.dateComponents([.day], from: first, to: last).day ?? 0, 120)
        let n = plan.studyDaysPerWeek
        var result: [StudyTask] = []
        var counter = 0
        let minutes = plan.minutesPerDay / plan.questsPerDay      // so a day adds up to the time they chose

        for offset in 0...span {
            let date = cal.date(byAdding: .day, value: offset, to: first)!
            let weekday = (cal.component(.weekday, from: date) + 5) % 7        // Monday = 0
            guard ((weekday + 1) * n) / 7 > (weekday * n) / 7 else { continue } // is this a study day?

            for slot in 0..<plan.questsPerDay {
                let kind = rotation[counter % rotation.count]
                counter += 1
                result.append(makeTask(kind: kind, material: plan.displayMaterial,
                                       minutes: minutes, date: date, order: slot))
            }
        }
        return result
    }
}

// MARK: - Sample data (previews only)

extension StudyPlan {
    static let preview = StudyPlan(goalName: "Final Exam",
                                   goalDate: Calendar.current.date(byAdding: .day, value: 24, to: .now) ?? .now,
                                   materialName: "Chapter 3 notes.pdf", studyDaysPerWeek: 5, minutesPerDay: 30)
}
