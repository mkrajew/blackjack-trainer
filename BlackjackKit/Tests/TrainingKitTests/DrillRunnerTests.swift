import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@MainActor
@Suite("Drill runner")
struct DrillRunnerTests {
    typealias Runner = DrillRunner<ScriptedDrill>

    static let immediate: @Sendable (Duration) async throws -> Void = { _ in }
    static let never: @Sendable (Duration) async throws -> Void = { _ in try await Task.sleep(for: .seconds(3600)) }

    func runner(
        _ steps: [DrillStep<Int>],
        questionLimit: Int? = nil,
        sleep: @escaping @Sendable (Duration) async throws -> Void = immediate
    ) -> Runner {
        let session = TrainingSession(drill: ScriptedDrill(steps: steps), questionLimit: questionLimit)
        return Runner(session: session, level: 1, questionLimit: questionLimit, sleep: sleep)
    }

    /// Lets the session and the runner's tasks run until `condition` holds.
    func waitUntil(_ runner: Runner, _ condition: (Runner) -> Bool) async {
        for _ in 0..<1000 where !condition(runner) {
            await Task.yield()
        }
    }

    func isAsking(_ runner: Runner) -> Bool {
        if case .asking = runner.phase { true } else { false }
    }

    func isAnswered(_ runner: Runner) -> Bool {
        if case .answered = runner.phase { true } else { false }
    }

    @Test("Cards move on after their duration and a right answer moves on by itself")
    func pacesBySelf() async {
        let cards = [card("Ah"), card("Td")]
        let runner = runner([.show(cards, duration: .seconds(1)), .ask(DrillPrompt(7, item: "seven"))])
        let run = Task { await runner.run() }
        await waitUntil(runner, isAsking)
        #expect(runner.cardsShown == 2)
        #expect(runner.showCount == 1)
        runner.answer(7)
        await run.value
        #expect(runner.correctCount == 1)
        #expect(runner.summary?.records.map(\.correct) == [true])
        #expect(runner.history.map(\.answer) == [7])
    }

    @Test("A wrong answer waits for Continue and keeps what the user said")
    func wrongWaits() async {
        let runner = runner([.ask(DrillPrompt(7, item: "seven")), .ask(DrillPrompt(3, item: "three"))])
        let run = Task { await runner.run() }
        await waitUntil(runner, isAsking)
        runner.answer(5)
        await waitUntil(runner, isAnswered)
        for _ in 0..<50 { await Task.yield() }
        guard case .answered(let answered) = runner.phase else {
            Issue.record("Expected the answer's feedback, got \(runner.phase)")
            return
        }
        #expect(answered.answer == 5)
        #expect(!answered.correct)
        #expect(answered.result.feedback == 7)
        #expect(runner.wrongCount == 1)
        runner.continue()
        await waitUntil(runner) { runner in
            if case .asking(let prompt) = runner.phase { prompt.question == 3 } else { false }
        }
        runner.answer(3)
        await run.value
        #expect(runner.summary?.records.map(\.correct) == [false, true])
    }

    @Test("When the timer runs out the runner submits no answer")
    func timeout() async {
        let runner = runner([.ask(DrillPrompt(7, item: "seven", timeLimit: TimeLimit(.seconds(2))))])
        let run = Task { await runner.run() }
        await waitUntil(runner, isAnswered)
        guard case .answered(let answered) = runner.phase else {
            Issue.record("Expected a timed out answer, got \(runner.phase)")
            return
        }
        #expect(answered.answer == nil)
        #expect(answered.timedOut)
        #expect(runner.timeoutCount == 1)
        runner.continue()
        await run.value
        #expect(runner.summary?.records.first?.timedOut == true)
    }

    @Test("A question starts the answer timer; answering stops it")
    func countdown() async {
        let runner = runner(
            [.ask(DrillPrompt(7, item: "seven", timeLimit: TimeLimit(.seconds(5))))],
            sleep: Self.never
        )
        let run = Task { await runner.run() }
        await waitUntil(runner, isAsking)
        #expect(runner.countdown?.total == .seconds(5))
        #expect(runner.countdown?.runningSince != nil)
        runner.answer(7)
        await waitUntil(runner, isAnswered)
        #expect(runner.countdown == nil)
        runner.close()
        await run.value
    }

    @Test("While paused answers are ignored and the timer stands still")
    func pause() async {
        let runner = runner(
            [.ask(DrillPrompt(7, item: "seven", timeLimit: TimeLimit(.seconds(5))))],
            sleep: Self.never
        )
        let run = Task { await runner.run() }
        await waitUntil(runner, isAsking)
        runner.togglePause()
        #expect(runner.isPaused)
        #expect(runner.countdown?.runningSince == nil)
        runner.answer(7)
        for _ in 0..<50 { await Task.yield() }
        #expect(isAsking(runner))
        runner.togglePause()
        #expect(!runner.isPaused)
        #expect(runner.countdown?.runningSince != nil)
        runner.answer(7)
        await waitUntil(runner, isAnswered)
        #expect(runner.correctCount == 1)
        runner.close()
        await run.value
    }

    @Test("Closing ends the session early with the answers so far")
    func close() async {
        let runner = runner(
            [.ask(DrillPrompt(7, item: "seven")), .ask(DrillPrompt(3, item: "three"))],
            sleep: Self.never
        )
        let run = Task { await runner.run() }
        await waitUntil(runner, isAsking)
        runner.answer(7)
        await waitUntil(runner, isAnswered)
        runner.close()
        await run.value
        #expect(runner.summary?.endedEarly == true)
        #expect(runner.summary?.records.count == 1)
    }

    @Test("Cards without a duration wait for the user to flip")
    func flip() async {
        let runner = runner(
            [.show([card("2c")], duration: nil), .show([card("3c")], duration: nil), .ask(DrillPrompt(1, item: "one"))]
        )
        let run = Task { await runner.run() }
        await waitUntil(runner) { $0.showCount == 1 }
        for _ in 0..<50 { await Task.yield() }
        #expect(runner.showCount == 1)
        runner.flip()
        await waitUntil(runner) { $0.showCount == 2 }
        runner.flip()
        await waitUntil(runner, isAsking)
        runner.answer(1)
        await run.value
        #expect(runner.cardsShown == 2)
    }

    @Test("A run timer starts with the first card and limits the final question")
    func runTimer() async {
        let session = TrainingSession(
            drill: ScriptedDrill(steps: [
                .show([card("2c")], duration: nil),
                .ask(DrillPrompt(1, item: "one", timeLimit: TimeLimit(.seconds(30), from: .firstCard))),
            ])
        )
        let runner = Runner(
            session: session, level: 1, questionLimit: nil, runTimeLimit: .seconds(30), sleep: Self.never)
        let run = Task { await runner.run() }
        await waitUntil(runner) { $0.showCount == 1 }
        #expect(runner.countdown?.total == .seconds(30))
        #expect(runner.countdown?.runningSince != nil)
        runner.flip()
        await waitUntil(runner, isAsking)
        #expect(runner.countdown?.total == .seconds(30))
        runner.answer(1)
        await waitUntil(runner, isAnswered)
        runner.close()
        await run.value
        #expect(runner.summary?.records.first?.correct == true)
    }

    @Test("A level change is reported")
    func levelChange() async {
        var steps: [DrillStep<Int>] = []
        for _ in 0..<3 { steps.append(.ask(DrillPrompt(1, item: "one"))) }
        let adaptive = AdaptiveController(
            config: AdaptiveConfig(window: 2, raiseAt: 2, lowerBelow: 0, minAnswersToLower: 2), levels: 1...3)
        let session = TrainingSession(drill: ScriptedDrill(steps: steps), adaptive: adaptive)
        let runner = Runner(session: session, level: 1, questionLimit: nil, sleep: Self.immediate)
        let run = Task { await runner.run() }
        for _ in 0..<3 {
            await waitUntil(runner, isAsking)
            runner.answer(1)
            await waitUntil(runner) { !isAsking($0) }
        }
        await run.value
        #expect(runner.level == 2)
        #expect(runner.levelChange?.from == 1)
        #expect(runner.levelChange?.to == 2)
    }
}
