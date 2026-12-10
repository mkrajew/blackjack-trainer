import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Training session")
struct SessionTests {
    typealias Session = TrainingSession<ScriptedDrill>

    let time = ManualClock()

    func record(
        _ item: String,
        correct: Bool,
        timedOut: Bool = false,
        after responseTime: Duration,
        level: Int = 1,
        at elapsed: Duration
    ) -> AnswerRecord {
        AnswerRecord(
            drill: .hiLoValues,
            item: item,
            correct: correct,
            timedOut: timedOut,
            responseTime: responseTime,
            level: level,
            date: ManualClock.startDate.addingTimeInterval(elapsed.seconds)
        )
    }

    @Test("A drill runs through a whole session: events in order, then the summary")
    func wholeSession() async {
        let log = VerdictLog()
        let cards = [card("Ah"), card("Td")]
        let drill = ScriptedDrill(
            steps: [
                .show(cards, duration: .seconds(1)),
                .ask(DrillPrompt(7, item: "seven")),
                .shuffle,
                .ask(DrillPrompt(3, item: "three", timeLimit: TimeLimit(.seconds(2)))),
            ],
            log: log
        )
        let session = Session(drill: drill, clock: time.clock)
        var events = session.events.makeAsyncIterator()

        #expect(await session.start())
        #expect(await events.next() == .showCards(cards, duration: .seconds(1)))
        time.advance(by: .seconds(1))
        #expect(await session.advance())
        #expect(await events.next() == .askQuestion(DrillPrompt(7, item: "seven")))
        time.advance(by: .milliseconds(1500))
        #expect(await session.submit(7))
        let first = record("seven", correct: true, after: .milliseconds(1500), at: .milliseconds(2500))
        #expect(await events.next() == .answerEvaluated(AnswerResult(record: first, feedback: 7)))
        #expect(await session.advance())
        #expect(await events.next() == .shuffled)
        #expect(await session.advance())
        #expect(await events.next() == .askQuestion(DrillPrompt(3, item: "three", timeLimit: TimeLimit(.seconds(2)))))
        time.advance(by: .milliseconds(500))
        #expect(await session.submit(4))
        let second = record("three", correct: false, after: .milliseconds(500), at: .seconds(3))
        #expect(await events.next() == .answerEvaluated(AnswerResult(record: second, feedback: 3)))
        #expect(await session.advance())

        let summary = SessionSummary(drill: .hiLoValues, records: [first, second], startLevel: 1, endLevel: 1)
        #expect(await events.next() == .finished(summary))
        #expect(await events.next() == nil)
        #expect(summary.correctCount == 1)
        #expect(summary.accuracy == 0.5)
        #expect(summary.averageResponseTime == .seconds(1))
        #expect(summary.mistakes == [second])
        #expect(log.all.map(\.question) == [7, 3])
        #expect(log.all.map(\.correct) == [true, false])
        #expect(log.all.map(\.date) == [first.date, second.date])
    }

    @Test("Calls that do not fit the current step are ignored")
    func callsOutOfTurn() async {
        let drill = ScriptedDrill(steps: [.ask(DrillPrompt(1, item: "one"))])
        let session = Session(drill: drill, clock: time.clock)
        var events = session.events.makeAsyncIterator()

        #expect(await !session.advance())
        #expect(await !session.submit(1))
        #expect(await session.start())
        #expect(await !session.start())
        _ = await events.next()
        #expect(await !session.advance())
        #expect(await session.submit(1))
        #expect(await !session.submit(1))
        _ = await events.next()
        #expect(await session.advance())
        if case .finished(let summary) = await events.next() {
            #expect(summary.records.count == 1)
            #expect(!summary.endedEarly)
        } else {
            Issue.record("Expected the summary")
        }
        #expect(await !session.start())
        #expect(await !session.advance())
        #expect(await !session.submit(1))
        #expect(await !session.end())
    }

    @Test("No answer within the limit is wrong and timed out, and the feedback still shows the right answer")
    func timeout() async {
        let log = VerdictLog()
        let drill = ScriptedDrill(
            steps: [.ask(DrillPrompt(5, item: "five", timeLimit: TimeLimit(.seconds(2))))], log: log)
        let session = Session(drill: drill, clock: time.clock)
        var events = session.events.makeAsyncIterator()
        await session.start()
        _ = await events.next()
        time.advance(by: .seconds(2))
        await session.submit(nil)
        let expected = record("five", correct: false, timedOut: true, after: .seconds(2), at: .seconds(2))
        #expect(await events.next() == .answerEvaluated(AnswerResult(record: expected, feedback: 5)))
        #expect(log.all.map(\.correct) == [false])
    }

    @Test("An answer after the limit is wrong even when it is right; one exactly at the limit counts")
    func lateAnswer() async {
        let log = VerdictLog()
        let limit = TimeLimit(.seconds(2))
        let drill = ScriptedDrill(
            steps: [
                .ask(DrillPrompt(5, item: "late", timeLimit: limit)),
                .ask(DrillPrompt(6, item: "edge", timeLimit: limit)),
            ],
            log: log
        )
        let session = Session(drill: drill, clock: time.clock)
        var events = session.events.makeAsyncIterator()
        await session.start()
        _ = await events.next()
        time.advance(by: .milliseconds(2001))
        await session.submit(5)
        let late = record("late", correct: false, timedOut: true, after: .milliseconds(2001), at: .milliseconds(2001))
        #expect(await events.next() == .answerEvaluated(AnswerResult(record: late, feedback: 5)))
        await session.advance()
        _ = await events.next()
        time.advance(by: .seconds(2))
        await session.submit(6)
        let edge = record("edge", correct: true, after: .seconds(2), at: .milliseconds(4001))
        #expect(await events.next() == .answerEvaluated(AnswerResult(record: edge, feedback: 6)))
        #expect(log.all.map(\.correct) == [false, true])
    }

    @Test("Time from the first card skips the time spent on checks in between")
    func firstCardTiming() async {
        let total = TimeLimit(.seconds(5), from: .firstCard)
        let drill = ScriptedDrill(steps: [
            .show([card("2c")], duration: nil),
            .show([card("3c")], duration: nil),
            .ask(DrillPrompt(1, item: "check")),
            .show([card("4c")], duration: nil),
            .ask(DrillPrompt(2, item: "deck", timeLimit: total)),
            .show([card("5c")], duration: nil),
            .ask(DrillPrompt(3, item: "second deck", timeLimit: total)),
            .ask(DrillPrompt(4, item: "no cards", timeLimit: total)),
        ])
        let driver = Driver(session: Session(drill: drill, clock: time.clock), time: time)
        await driver.session.start()
        await driver.step(1)
        await driver.step(1)
        // The check takes 10 s and its feedback 1 s more; neither counts.
        #expect(await driver.answer(1, after: 10)?.responseTime == .seconds(10))
        await driver.step(1)
        await driver.step(1)
        let deck = await driver.answer(2, after: 1)
        #expect(deck?.responseTime == .seconds(4))
        #expect(deck?.correct == true)
        // The next run starts at its own first card.
        await driver.step(1)
        await driver.step(3)
        let secondDeck = await driver.answer(3, after: 3)
        #expect(secondDeck?.responseTime == .seconds(6))
        #expect(secondDeck?.timedOut == true)
        // Without cards before it, the time runs from the question.
        await driver.step(1)
        #expect(await driver.answer(4, after: 2)?.responseTime == .seconds(2))
    }

    /// Moves the clock, then the session, and reads the event that follows.
    final class Driver: Sendable {
        let session: Session
        let time: ManualClock

        init(session: Session, time: ManualClock) {
            self.session = session
            self.time = time
        }

        func step(_ seconds: Int) async {
            time.advance(by: .seconds(seconds))
            await session.advance()
        }

        func answer(_ value: Int, after seconds: Int) async -> AnswerRecord? {
            time.advance(by: .seconds(seconds))
            await session.submit(value)
            for await event in session.events {
                if case .answerEvaluated(let result) = event { return result.record }
            }
            return nil
        }
    }

    @Test("The session ends after its question limit")
    func questionLimit() async {
        let session = TrainingSession(drill: LevelDrill(), questionLimit: 2, clock: time.clock)
        var events = session.events.makeAsyncIterator()
        await session.start()
        _ = await events.next()
        await session.submit(1)
        _ = await events.next()
        await session.advance()
        _ = await events.next()
        await session.submit(2)
        _ = await events.next()
        await session.advance()
        guard case .finished(let summary) = await events.next() else {
            Issue.record("Expected the summary")
            return
        }
        #expect(summary.records.map(\.correct) == [true, false])
        #expect(!summary.endedEarly)
        #expect(summary.adaptiveState == nil)
    }

    @Test("Ending early drops the waiting question; ending after the last answer is not early")
    func endEarly() async {
        let early = TrainingSession(drill: LevelDrill(), questionLimit: 3, clock: time.clock)
        var events = early.events.makeAsyncIterator()
        await early.start()
        _ = await events.next()
        #expect(await early.end())
        #expect(await !early.end())
        #expect(
            await events.next()
                == .finished(
                    SessionSummary(
                        drill: .strategyFlashcards, records: [], startLevel: 1, endLevel: 1, endedEarly: true)))
        #expect(await events.next() == nil)

        let complete = TrainingSession(drill: LevelDrill(), questionLimit: 1, clock: time.clock)
        var completeEvents = complete.events.makeAsyncIterator()
        await complete.start()
        await complete.submit(1)
        await complete.end()
        _ = await completeEvents.next()
        _ = await completeEvents.next()
        guard case .finished(let summary) = await completeEvents.next() else {
            Issue.record("Expected the summary")
            return
        }
        #expect(!summary.endedEarly)
        #expect(summary.records.count == 1)
    }

    @Test("An exam session leaves the feedback out")
    func hiddenFeedback() async {
        let drill = ScriptedDrill(steps: [.ask(DrillPrompt(9, item: "nine"))])
        let session = Session(drill: drill, revealsAnswers: false, clock: time.clock)
        var events = session.events.makeAsyncIterator()
        await session.start()
        _ = await events.next()
        await session.submit(9)
        guard case .answerEvaluated(let result) = await events.next() else {
            Issue.record("Expected an evaluation")
            return
        }
        #expect(result.record.correct)
        #expect(result.feedback == nil)
    }

    @Test("The adaptive controller sets the starting level and moves it; later questions use the new level")
    func adaptiveLevels() async {
        let config = AdaptiveConfig(window: 2, raiseAt: 2, lowerBelow: 0.5, minAnswersToLower: 2)
        let adaptive = AdaptiveController(config: config, levels: 1...3, state: .init(level: 2))
        let session = TrainingSession(drill: LevelDrill(), adaptive: adaptive, clock: time.clock)
        var events = session.events.makeAsyncIterator()
        await session.start()
        #expect(await events.next() == .askQuestion(DrillPrompt(2, item: "level-2")))
        await session.submit(2)
        _ = await events.next()
        await session.advance()
        _ = await events.next()
        await session.submit(2)
        guard case .answerEvaluated(let result) = await events.next() else {
            Issue.record("Expected an evaluation")
            return
        }
        #expect(result.record.level == 2)
        #expect(await events.next() == .difficultyChanged(from: 2, to: 3))
        await session.advance()
        #expect(await events.next() == .askQuestion(DrillPrompt(3, item: "level-3")))
        await session.submit(nil)
        _ = await events.next()
        await session.advance()
        _ = await events.next()
        await session.submit(nil)
        _ = await events.next()
        #expect(await events.next() == .difficultyChanged(from: 3, to: 2))
        await session.end()
        guard case .finished(let summary) = await events.next() else {
            Issue.record("Expected the summary")
            return
        }
        #expect(summary.startLevel == 2)
        #expect(summary.endLevel == 2)
        #expect(summary.adaptiveState == AdaptiveController.State(level: 2))
        #expect(summary.endedEarly)
    }

    @Test("The event stream finishes when the session goes away")
    func streamEndsWithSession() async {
        var session: Session? = Session(drill: ScriptedDrill(steps: []), clock: time.clock)
        let events = session!.events
        session = nil
        var iterator = events.makeAsyncIterator()
        #expect(await iterator.next() == nil)
    }

    @Test("Summary of an empty session")
    func emptySummary() {
        let summary = SessionSummary(drill: .runningCount, records: [], startLevel: 1, endLevel: 1)
        #expect(summary.accuracy == nil)
        #expect(summary.averageResponseTime == nil)
        let timedOut = record("x", correct: false, timedOut: true, after: .seconds(3), at: .seconds(3))
        #expect(
            SessionSummary(drill: .runningCount, records: [timedOut], startLevel: 1, endLevel: 1).averageResponseTime
                == nil)
    }

    @Test("Records and summaries round-trip through JSON")
    func recordsRoundTrip() throws {
        let answer = record(
            "hard-16-vs-T", correct: false, timedOut: true, after: .milliseconds(3250), level: 4, at: .seconds(7))
        let summary = SessionSummary(
            drill: .strategyFlashcards,
            records: [answer],
            startLevel: 4,
            endLevel: 3,
            adaptiveState: .init(level: 3, recent: [true, false]),
            endedEarly: true
        )
        let decoded = try JSONDecoder().decode(SessionSummary.self, from: JSONEncoder().encode(summary))
        #expect(decoded == summary)
        let limit = TimeLimit(.seconds(30), from: .firstCard)
        #expect(try JSONDecoder().decode(TimeLimit.self, from: JSONEncoder().encode(limit)) == limit)
    }

    @Test("Session lengths per drill follow D18 D1")
    func sessionLengths() {
        #expect(DrillKind.strategyFlashcards.questionsPerSession == 20)
        #expect(DrillKind.hiLoValues.questionsPerSession == 20)
        #expect(DrillKind.rulesQuiz.questionsPerSession == 10)
        #expect(DrillKind.runningCount.questionsPerSession == 10)
        #expect(DrillKind.deckCountdown.questionsPerSession == 1)
        #expect(LevelDrill().levels == 1...3)
    }

    @Test("The live clock runs forward from zero and gives the current date")
    func liveClock() {
        let clock = TrainingClock.live
        let first = clock.elapsed()
        #expect(first >= .zero)
        #expect(clock.elapsed() >= first)
        #expect(abs(clock.date().timeIntervalSinceNow) < 5)
    }
}
