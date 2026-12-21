import Foundation
import SwiftData
import Testing
import TrainingKit

@testable import BlackjackTrainer

@MainActor
@Suite("Training store")
struct TrainingStoreTests {
    private let container: ModelContainer
    private let store: TrainingStore
    /// A fixed noon (UTC), so dates and days do not depend on when the tests run.
    private let start = Date(timeIntervalSince1970: 1_800_014_400)
    private let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    init() throws {
        container = try .training(inMemory: true)
        store = TrainingStore(container: container)
    }

    private func answer(
        _ item: String,
        drill: DrillKind = .strategyFlashcards,
        correct: Bool,
        at seconds: Double,
        level: Int = 1,
        timedOut: Bool = false
    ) -> AnswerRecord {
        AnswerRecord(
            drill: drill,
            item: item,
            correct: correct,
            timedOut: timedOut,
            responseTime: .milliseconds(1_250),
            level: level,
            date: start.addingTimeInterval(seconds)
        )
    }

    private func session(_ records: [AnswerRecord], drill: DrillKind = .strategyFlashcards) -> SessionSummary {
        SessionSummary(
            drill: drill,
            records: records,
            startLevel: 1,
            endLevel: 1,
            adaptiveState: AdaptiveController.State(level: 1)
        )
    }

    @Test("A new store is empty")
    func startsEmpty() throws {
        #expect(store.progress == LearnerProgress())
        #expect(store.adaptiveState(for: .strategyFlashcards) == nil)
        #expect(try store.answers(for: Set(DrillKind.allCases), limit: 50).isEmpty)
        #expect(try store.practiceDays(calendar: utc).isEmpty)
        #expect(try store.exams().isEmpty)
    }

    @Test("A session is kept with every answer; its answers update mastery and the highest level")
    func recordsSession() throws {
        let records = [
            answer("hard-16-vs-T", correct: true, at: 0),
            answer("soft-18-vs-9", correct: false, at: 5, timedOut: true),
            answer("hard-16-vs-T", correct: true, at: 10, level: 2),
        ]
        let summary = SessionSummary(
            drill: .strategyFlashcards,
            records: records,
            startLevel: 1,
            endLevel: 2,
            adaptiveState: AdaptiveController.State(level: 2)
        )
        try store.record(summary, finishedAt: start.addingTimeInterval(20))

        #expect(try store.answers(for: [.strategyFlashcards], limit: 10) == records)
        var expected = LearnerProgress()
        expected.record(summary)
        #expect(store.progress == expected)
        #expect(store.progress.highestLevels[.strategyFlashcards] == 2)
        #expect(store.progress.mastery["hard-16-vs-T"]?.box == 2)
        #expect(store.progress.mastery["soft-18-vs-9"]?.box == 0)
    }

    @Test("A drill's adaptive level carries over to the next session and survives a restart (D18 A4)")
    func adaptiveStateCarriesOver() throws {
        let state = AdaptiveController.State(level: 3, recent: [true, false, true])
        let summary = SessionSummary(
            drill: .hiLoValues,
            records: [answer("hi-lo:K", drill: .hiLoValues, correct: true, at: 0, level: 3)],
            startLevel: 2,
            endLevel: 3,
            adaptiveState: state
        )
        try store.record(summary, finishedAt: start)
        #expect(store.adaptiveState(for: .hiLoValues) == state)
        #expect(store.adaptiveState(for: .runningCount) == nil)

        let reopened = TrainingStore(container: container)
        #expect(reopened.adaptiveState(for: .hiLoValues) == state)
        #expect(reopened.progress == store.progress)
    }

    @Test("A session without adaptation (an exam) leaves the drill's adaptive level alone")
    func examKeepsAdaptiveLevel() throws {
        let practice = AdaptiveController.State(level: 2, recent: [true])
        try store.record(
            SessionSummary(
                drill: .strategyFlashcards,
                records: [answer("hard-12-vs-3", correct: true, at: 0)],
                startLevel: 2,
                endLevel: 2,
                adaptiveState: practice
            ),
            finishedAt: start
        )
        let exam = SessionSummary(
            drill: .strategyFlashcards,
            records: [answer("pair-8-vs-A", correct: true, at: 60, level: 5)],
            startLevel: 5,
            endLevel: 5
        )
        let result = ExamResult(
            chapter: "basic-strategy", passed: false, correct: 1, questions: 50, date: start, mistakes: [])
        try store.record(exam, exam: result, finishedAt: start.addingTimeInterval(90))

        #expect(store.adaptiveState(for: .strategyFlashcards) == practice)
        #expect(store.progress.highestLevels[.strategyFlashcards] == 2)
    }

    @Test("Exam results are kept in order; a pass keeps the date of the first pass")
    func examKeepsFirstPass() throws {
        let day: TimeInterval = 86_400
        let results = [
            ExamResult(
                chapter: "basic-strategy", passed: false, correct: 44, questions: 50, date: start,
                mistakes: ["hard-16-vs-T", "soft-18-vs-9"]),
            ExamResult(
                chapter: "basic-strategy", passed: true, correct: 49, questions: 50,
                date: start.addingTimeInterval(day), mistakes: ["pair-9-vs-7"]),
            ExamResult(
                chapter: "basic-strategy", passed: true, correct: 50, questions: 50,
                date: start.addingTimeInterval(2 * day), mistakes: []),
        ]
        for result in results {
            let summary = SessionSummary(drill: .strategyFlashcards, records: [], startLevel: 5, endLevel: 5)
            try store.record(summary, exam: result, finishedAt: result.date)
        }

        #expect(store.progress.passedExams["basic-strategy"] == results[1].date)
        #expect(try store.exams() == results)
        #expect(TrainingStore(container: container).progress.passedExams["basic-strategy"] == results[1].date)
    }

    @Test("Answers for a chapter: only its drills, the latest ones, oldest first")
    func latestAnswers() throws {
        let first = (0..<5).map { answer("hard-12-vs-\($0 + 2)", correct: true, at: Double($0)) }
        let values = (0..<3).map { answer("hi-lo:\($0 + 2)", drill: .hiLoValues, correct: true, at: 100 + Double($0)) }
        let second = (0..<5).map { answer("soft-17-vs-\($0 + 2)", correct: $0 != 2, at: 200 + Double($0)) }
        try store.record(session(first), finishedAt: start.addingTimeInterval(10))
        try store.record(session(values, drill: .hiLoValues), finishedAt: start.addingTimeInterval(110))
        try store.record(session(second), finishedAt: start.addingTimeInterval(210))

        let latest = try store.answers(for: [.strategyFlashcards, .rulesQuiz], limit: 7)
        #expect(latest == Array((first + second).suffix(7)))
        #expect(try store.answers(for: [.hiLoValues], limit: 50) == values)
    }

    @Test("Answers since a date: only these drills, from that date on, oldest first")
    func answersSince() throws {
        let first = (0..<3).map { answer("hard-12-vs-\($0 + 2)", correct: true, at: Double($0)) }
        let values = (0..<2).map { answer("hi-lo:\($0 + 2)", drill: .hiLoValues, correct: false, at: 50 + Double($0)) }
        let second = (0..<3).map { answer("soft-17-vs-\($0 + 2)", correct: $0 != 1, at: 100 + Double($0)) }
        try store.record(session(second), finishedAt: start.addingTimeInterval(110))
        try store.record(session(first), finishedAt: start.addingTimeInterval(10))
        try store.record(session(values, drill: .hiLoValues), finishedAt: start.addingTimeInterval(60))

        #expect(try store.answers(for: [.strategyFlashcards], since: nil) == first + second)
        #expect(
            try store.answers(for: [.strategyFlashcards], since: start.addingTimeInterval(2)) == [first[2]] + second)
        #expect(
            try store.answers(for: [.strategyFlashcards, .hiLoValues], since: start.addingTimeInterval(50)).count == 5)
        #expect(try store.answers(for: [.rulesQuiz], since: nil).isEmpty)
    }

    @Test("Practice days: one per day with a finished session, oldest first")
    func practiceDays() throws {
        let hour: TimeInterval = 3_600
        for offset in [2 * 24 * hour, 0, hour] {
            try store.record(session([]), finishedAt: start.addingTimeInterval(offset))
        }
        #expect(
            try store.practiceDays(calendar: utc) == [
                utc.startOfDay(for: start),
                utc.startOfDay(for: start.addingTimeInterval(2 * 24 * hour)),
            ])
    }

    @Test("Playing every guided round passes the introduction, and it is kept")
    func introductionRounds() throws {
        let library = try IntroLibrary.builtIn()
        let rounds = library.scenarios(inChapter: "the-game")
        for scenario in rounds.dropLast() { try store.markScenarioPlayed(scenario, date: start) }
        #expect(store.progress.completedScenarios.count == rounds.count - 1)
        #expect(store.progress.passedExams["the-game"] == nil)
        try store.markScenarioPlayed(try #require(rounds.last), date: start)
        #expect(store.progress.passedExams["the-game"] == start)
        #expect(TrainingStore(container: container).progress.completedScenarios == Set(rounds.map(\.id)))
    }

    @Test("Skipping the introduction passes it without playing")
    func skippingIntroduction() throws {
        try store.skipIntroduction("the-game", date: start)
        #expect(store.progress.passedExams["the-game"] == start)
        #expect(store.progress.completedScenarios.isEmpty)
        #expect(TrainingStore(container: container).progress.passedExams["the-game"] == start)
    }

    @Test("The stored answers drive the curriculum: a passed chapter needs review after 14 days without practice")
    func feedsCurriculum() throws {
        let curriculum = try Curriculum.builtIn()
        let chapter = try #require(curriculum.chapter("basic-strategy"))
        let pass = ExamResult(
            chapter: chapter.id, passed: true, correct: 50, questions: 50, date: start, mistakes: [])
        try store.record(
            SessionSummary(drill: .strategyFlashcards, records: [], startLevel: 5, endLevel: 5),
            exam: pass,
            finishedAt: start
        )
        let records = try store.answers(for: Set(chapter.drills), limit: Curriculum.reviewWindow)
        let day: TimeInterval = 86_400

        #expect(
            curriculum.status(
                of: chapter, progress: store.progress, records: records, now: start.addingTimeInterval(day))
                == .passed)
        #expect(
            curriculum.status(
                of: chapter, progress: store.progress, records: records, now: start.addingTimeInterval(15 * day))
                == .needsReview)
    }

    @Test("A seen lesson survives a restart and is cleared by reset")
    func seenLessons() throws {
        try store.markLessonSeen("hi-lo-values")
        try store.markLessonSeen("hi-lo-values")
        #expect(store.progress.seenLessons == ["hi-lo-values"])
        #expect(TrainingStore(container: container).progress.seenLessons == ["hi-lo-values"])
        try store.reset()
        #expect(store.progress.seenLessons.isEmpty)
    }

    @Test("Reset deletes every session, answer, exam and level")
    func reset() throws {
        try store.record(
            SessionSummary(
                drill: .runningCount,
                records: [answer("running-count", drill: .runningCount, correct: true, at: 0, level: 2)],
                startLevel: 1,
                endLevel: 2,
                adaptiveState: AdaptiveController.State(level: 2)
            ),
            exam: ExamResult(
                chapter: "running-count", passed: true, correct: 3, questions: 3, date: start, mistakes: []),
            finishedAt: start
        )
        try store.reset()

        #expect(store.progress == LearnerProgress())
        #expect(store.adaptiveState(for: .runningCount) == nil)
        #expect(try store.answers(for: Set(DrillKind.allCases), limit: 50).isEmpty)
        #expect(try store.practiceDays(calendar: utc).isEmpty)
        #expect(try store.exams().isEmpty)
        let context = container.mainContext
        #expect(try context.fetchCount(FetchDescriptor<StoredSession>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<StoredProgress>()) == 0)
        #expect(TrainingStore(container: container).progress == LearnerProgress())
    }

    @Test("Preview sample data: a week of practice in three drills")
    func previewSamples() throws {
        let preview = TrainingStore.preview(now: start)
        #expect(try preview.practiceDays(calendar: utc).count == 6)
        #expect(try preview.answers(for: [.strategyFlashcards], limit: 200).count == 100)
        #expect(preview.adaptiveState(for: .hiLoValues)?.level == 3)
        #expect(preview.progress.highestLevels[.runningCount] == 2)
    }
}
