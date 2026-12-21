import Foundation
import Observation
import SwiftData
import TrainingKit

/// The user's training record: every finished session with its answers, exam results, and the learner's state
/// (mastery, highest levels, passed exams, seen lessons, each drill's adaptive level).
///
/// The app creates one at its root and puts it in the environment. Screens record a finished session with
/// ``record(_:exam:finishedAt:)`` and read ``progress`` and ``adaptiveState(for:)`` to start the next one, so the
/// level carries over between sessions (D18 A4). TrainingKit computes everything; this only keeps it.
@Observable
final class TrainingStore {
    /// Mastery, highest levels and passed exams, as last saved.
    private(set) var progress: LearnerProgress
    /// Each drill's adaptive level and recent answers, as last saved.
    private(set) var adaptiveStates: [DrillKind: AdaptiveController.State]

    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let context: ModelContext

    /// Reads the learner's state from `container`, or starts empty.
    init(container: ModelContainer) {
        self.container = container
        context = container.mainContext
        let row = try? context.fetch(FetchDescriptor<StoredProgress>()).first
        progress =
            row.flatMap { try? JSONDecoder().decode(LearnerProgress.self, from: $0.learnerProgress) }
            ?? LearnerProgress()
        adaptiveStates =
            row.flatMap {
                try? JSONDecoder().decode([DrillKind: AdaptiveController.State].self, from: $0.adaptiveStates)
            } ?? [:]
    }

    /// The stored level and window of a drill, to pass to its `AdaptiveController`; `nil` before its first session.
    func adaptiveState(for drill: DrillKind) -> AdaptiveController.State? {
        adaptiveStates[drill]
    }

    /// Keeps a finished session: its answers, the mastery and highest level they give, and the drill's adaptive
    /// state. For an exam, pass its graded result as well. Everything is saved together or not at all.
    func record(_ summary: SessionSummary, exam: ExamResult? = nil, finishedAt: Date = .now) throws {
        var newProgress = progress
        newProgress.record(summary)
        if let exam { newProgress.record(exam) }
        var newStates = adaptiveStates
        if let state = summary.adaptiveState { newStates[summary.drill] = state }

        let session = StoredSession(
            drill: summary.drill.rawValue,
            startedAt: summary.records.first?.date ?? finishedAt,
            finishedAt: finishedAt,
            startLevel: summary.startLevel,
            endLevel: summary.endLevel,
            endedEarly: summary.endedEarly,
            examChapter: exam?.chapter
        )
        context.insert(session)
        for record in summary.records {
            let answer = StoredAnswer(record)
            context.insert(answer)
            answer.session = session
        }
        if let exam {
            context.insert(StoredExam(exam))
        }
        do {
            try saveState(progress: newProgress, adaptiveStates: newStates)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        progress = newProgress
        adaptiveStates = newStates
    }

    /// Remembers that the user has read a lesson to the end.
    func markLessonSeen(_ id: String) throws {
        guard !progress.seenLessons.contains(id) else { return }
        var newProgress = progress
        newProgress.seenLessons.insert(id)
        do {
            try saveState(progress: newProgress, adaptiveStates: adaptiveStates)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        progress = newProgress
    }

    /// Remembers that the user played a guided round to its end; with every round of its chapter played, the
    /// introduction is passed (D23).
    func markScenarioPlayed(_ scenario: IntroScenario, date: Date = .now) throws {
        guard let library = try? IntroLibrary.builtIn() else { return }
        var newProgress = progress
        newProgress.complete(scenario, in: library, at: date)
        try save(newProgress)
    }

    /// Passes the introduction without playing it, for a player who knows the game.
    func skipIntroduction(_ chapter: String, date: Date = .now) throws {
        var newProgress = progress
        newProgress.skipIntroduction(chapter, at: date)
        try save(newProgress)
    }

    private func save(_ newProgress: LearnerProgress) throws {
        guard newProgress != progress else { return }
        do {
            try saveState(progress: newProgress, adaptiveStates: adaptiveStates)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        progress = newProgress
    }

    /// The latest `limit` answers of these drills, oldest first: what `Curriculum.needsReview` and
    /// `Curriculum.status` need for a chapter (pass `Curriculum.reviewWindow`).
    func answers(for drills: Set<DrillKind>, limit: Int) throws -> [AnswerRecord] {
        let names = drills.map(\.rawValue)
        var descriptor = FetchDescriptor<StoredAnswer>(
            predicate: #Predicate { names.contains($0.drill) },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return try context.fetch(descriptor).compactMap(\.answerRecord).reversed()
    }

    /// Every answer of these drills on or after `start` (all of them when `nil`), oldest first: the Stats charts and
    /// the strategy heatmap.
    func answers(for drills: Set<DrillKind>, since start: Date?) throws -> [AnswerRecord] {
        let names = drills.map(\.rawValue)
        let from = start ?? .distantPast
        let descriptor = FetchDescriptor<StoredAnswer>(
            predicate: #Predicate { names.contains($0.drill) && $0.date >= from },
            sortBy: [SortDescriptor(\.date)]
        )
        return try context.fetch(descriptor).compactMap(\.answerRecord)
    }

    /// The days with at least one finished session, as the start of each day in `calendar`, oldest first: the
    /// streak and the week strip.
    func practiceDays(calendar: Calendar = .current) throws -> [Date] {
        var descriptor = FetchDescriptor<StoredSession>(sortBy: [SortDescriptor(\.finishedAt)])
        descriptor.propertiesToFetch = [\.finishedAt]
        let days = try context.fetch(descriptor).map { calendar.startOfDay(for: $0.finishedAt) }
        return Array(Set(days)).sorted()
    }

    /// Every exam taken, oldest first.
    func exams() throws -> [ExamResult] {
        try context.fetch(FetchDescriptor<StoredExam>(sortBy: [SortDescriptor(\.date)])).map(\.examResult)
    }

    /// Deletes every session, answer, exam result and the learner's state. Settings are not training data and stay.
    ///
    /// Deletes objects one by one rather than with batch deletes: a batch delete of answers fails on their inverse
    /// relationship to the session, and deleting a session cascades to its answers.
    func reset() throws {
        do {
            for session in try context.fetch(FetchDescriptor<StoredSession>()) { context.delete(session) }
            for answer in try context.fetch(FetchDescriptor<StoredAnswer>()) { context.delete(answer) }
            for exam in try context.fetch(FetchDescriptor<StoredExam>()) { context.delete(exam) }
            for row in try context.fetch(FetchDescriptor<StoredProgress>()) { context.delete(row) }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        progress = LearnerProgress()
        adaptiveStates = [:]
    }

    /// Writes the learner's state into its row, creating the row the first time. Does not save the context.
    private func saveState(progress: LearnerProgress, adaptiveStates: [DrillKind: AdaptiveController.State]) throws {
        let encoder = JSONEncoder()
        let progressData = try encoder.encode(progress)
        let statesData = try encoder.encode(adaptiveStates)
        if let row = try context.fetch(FetchDescriptor<StoredProgress>()).first {
            row.learnerProgress = progressData
            row.adaptiveStates = statesData
        } else {
            context.insert(StoredProgress(learnerProgress: progressData, adaptiveStates: statesData))
        }
    }
}

extension StoredAnswer {
    convenience init(_ record: AnswerRecord) {
        let parts = record.responseTime.components
        self.init(
            drill: record.drill.rawValue,
            item: record.item,
            correct: record.correct,
            timedOut: record.timedOut,
            responseTime: Double(parts.seconds) + Double(parts.attoseconds) / 1e18,
            level: record.level,
            date: record.date
        )
    }

    /// The TrainingKit value, or `nil` for a drill this version does not know.
    var answerRecord: AnswerRecord? {
        guard let kind = DrillKind(rawValue: drill) else { return nil }
        return AnswerRecord(
            drill: kind,
            item: item,
            correct: correct,
            timedOut: timedOut,
            responseTime: .seconds(responseTime),
            level: level,
            date: date
        )
    }
}

extension StoredExam {
    convenience init(_ result: ExamResult) {
        self.init(
            chapter: result.chapter,
            passed: result.passed,
            correct: result.correct,
            questions: result.questions,
            date: result.date,
            mistakes: result.mistakes
        )
    }

    var examResult: ExamResult {
        ExamResult(
            chapter: chapter, passed: passed, correct: correct, questions: questions, date: date, mistakes: mistakes)
    }
}
