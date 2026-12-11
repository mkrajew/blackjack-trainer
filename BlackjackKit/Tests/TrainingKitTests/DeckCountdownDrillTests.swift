import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Deck countdown")
struct DeckCountdownDrillTests {
    typealias Countdown = DeckCountdownDrill

    struct Run {
        var cards: [Card] = []
        var questions: [(prompt: DrillPrompt<Countdown.Question>, evaluation: DrillEvaluation<Countdown.Feedback>)] = []
    }

    /// Flips the whole deck, answering every question right from an independent ``Counter``.
    func run(_ drill: inout Countdown, system: CountingSystem = .hiLo) -> Run {
        var counter = Counter(system: system, decks: 1)
        var run = Run()
        while let step = drill.nextStep() {
            switch step {
            case .show(let cards, let duration):
                #expect(cards.count == 1)
                #expect(duration == nil)
                counter.count(cards)
                run.cards += cards
            case .ask(let prompt):
                let answer: Countdown.Answer
                switch prompt.question {
                case .check(let seen):
                    #expect(seen == run.cards.count)
                    answer = .count(counter.runningCount)
                case .runningCount:
                    answer = .count(counter.runningCount)
                case .hiddenCardGroup:
                    answer = .group(Countdown.CardGroup(tag: -counter.runningCount))
                }
                let evaluation = drill.evaluate(answer, to: prompt.question)
                #expect(evaluation.correct)
                #expect(evaluation.feedback.runningCount == counter.runningCount)
                #expect(!drill.evaluate(nil, to: prompt.question).correct)
                run.questions.append((prompt, evaluation))
            case .shuffle:
                Issue.record("One deck, no shuffle")
            case .table:
                Issue.record("No table in a deck countdown")
            }
        }
        #expect(drill.nextStep() == nil)
        return run
    }

    @Test("The ladder follows D18 C6")
    func ladder() {
        #expect(Countdown.ladder.map(\.timeLimit) == [60, 45, 35, 30, 30, 25].map { .seconds($0) })
        #expect(Countdown.ladder.map(\.hidesCard) == [false, false, false, false, true, true])
        #expect(Countdown(seed: 1).levelCount == 6)
        #expect(Countdown(level: 0, seed: 1).currentLevel == Countdown.ladder[0])
    }

    @Test(
        "Without a hidden card: the whole deck, then its count against the clock from the first card", arguments: 1...4)
    func wholeDeck(level: Int) {
        var drill = Countdown(level: level, seed: UInt64(level))
        let run = run(&drill)
        #expect(Set(run.cards) == Set(Card.deck))
        #expect(run.cards.count == 52)
        #expect(run.questions.count == 1)
        let final = run.questions[0]
        #expect(final.prompt.question == .runningCount)
        #expect(final.prompt.item == Countdown.countItem)
        #expect(final.prompt.timeLimit == TimeLimit(Countdown.ladder[level - 1].timeLimit, from: .firstCard))
        #expect(final.evaluation.feedback == .init(runningCount: 0, hiddenCard: nil))
    }

    @Test("With a hidden card: 51 cards, then the hidden card's group", arguments: 5...6)
    func hiddenCard(level: Int) throws {
        var drill = Countdown(level: level, seed: UInt64(level) * 7)
        let run = run(&drill)
        #expect(run.cards.count == 51)
        let final = try #require(run.questions.last)
        #expect(final.prompt.question == .hiddenCardGroup)
        #expect(final.prompt.item == Countdown.hiddenCardItem)
        let hidden = try #require(final.evaluation.feedback.hiddenCard)
        #expect(!run.cards.contains(hidden))
        #expect(Set(run.cards + [hidden]) == Set(Card.deck))
        let group = Countdown.CardGroup(tag: CountingSystem.hiLo.tag(for: hidden.rank))
        #expect(drill.evaluate(.group(group), to: .hiddenCardGroup).correct)
        let wrong = Countdown.CardGroup.allCases.first { $0 != group }!
        #expect(!drill.evaluate(.group(wrong), to: .hiddenCardGroup).correct)
        #expect(!drill.evaluate(.count(0), to: .hiddenCardGroup).correct)
    }

    @Test("Every hidden group occurs")
    func allGroups() {
        let groups = Set(
            (0..<30).map { seed in
                var drill = Countdown(level: 6, seed: UInt64(seed))
                return run(&drill).questions.last!.evaluation.feedback.hiddenCard.map {
                    Countdown.CardGroup(tag: CountingSystem.hiLo.tag(for: $0.rank))
                }
            }
        )
        #expect(groups == [.low, .neutral, .high])
    }

    @Test("Card groups follow the sign of the tag")
    func cardGroups() {
        #expect(Countdown.CardGroup(tag: 1) == .low)
        #expect(Countdown.CardGroup(tag: 0.5) == .low)
        #expect(Countdown.CardGroup(tag: 0) == .neutral)
        #expect(Countdown.CardGroup(tag: -1) == .high)
    }

    @Test("Exam checks come at distinct random points, without a time limit")
    func checks() {
        var drill = Countdown(level: 5, checks: 2, seed: 3)
        let run = run(&drill)
        let checks = run.questions.filter { $0.prompt.item == Countdown.checkItem }
        #expect(checks.count == 2)
        #expect(checks.allSatisfy { $0.prompt.timeLimit == nil })
        #expect(Set(checks.map(\.prompt.question)).count == 2)
        #expect(run.questions.count == 3)
    }

    @Test("Half-point systems work")
    func halfPoints() {
        var drill = Countdown(system: halvesSystem, level: 6, checks: 1, seed: 4)
        #expect(run(&drill, system: halvesSystem).questions.count == 2)
    }

    @Test("A seed replays the same deck")
    func replay() {
        var first = Countdown(level: 5, checks: 2, seed: 8)
        var second = Countdown(level: 5, checks: 2, seed: 8)
        #expect((0..<60).map { _ in first.nextStep() } == (0..<60).map { _ in second.nextStep() })
    }

    @Test("In a session the clock runs from the first card and pauses for checks")
    func sessionClock() async {
        func play(flip: Duration) async -> SessionSummary? {
            let time = ManualClock()
            let session = TrainingSession(drill: Countdown(level: 4, checks: 1, seed: 2), clock: time.clock)
            var counter = Counter(system: .hiLo, decks: 1)
            await session.start()
            for await event in session.events {
                switch event {
                case .showCards(let cards, _):
                    counter.count(cards)
                    time.advance(by: flip)
                    await session.advance()
                case .askQuestion:
                    // The check's 20 s do not count; the final answer's 20 s do.
                    time.advance(by: .seconds(20))
                    await session.submit(.count(counter.runningCount))
                case .answerEvaluated:
                    await session.advance()
                case .finished(let summary):
                    return summary
                default:
                    break
                }
            }
            return nil
        }
        // 52 flips: 26 s plus the final 20 s is over 30 s; 52 × 0.15 s plus 20 s is within it.
        let slow = await play(flip: .milliseconds(500))
        #expect(slow?.records.map(\.correct) == [true, false])
        #expect(slow?.records.last?.timedOut == true)
        let fast = await play(flip: .milliseconds(150))
        #expect(fast?.records.map(\.correct) == [true, true])
        #expect(fast?.records.last?.responseTime == .milliseconds(150 * 52) + .seconds(20))
    }
}
