import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Running count")
struct RunningCountDrillTests {
    @Test("The ladder follows D18 C5")
    func ladder() {
        let ladder = RunningCountDrill.ladder
        #expect(ladder.map(\.groupSize) == [1...1, 1...1, 1...1, 1...1, 1...1, 2...3, 2...4, 2...4])
        #expect(ladder.map(\.pace) == [2000, 1500, 1000, 750, 500, 1500, 1200, 800].map { .milliseconds($0) })
        #expect(ladder.map(\.checkEvery) == [5...10, 8...15] + Array(repeating: 10...20, count: 6))
        #expect(RunningCountDrill(seed: 1).levelCount == 8)
        #expect(RunningCountDrill(level: 12, seed: 1).currentLevel == ladder[7])
    }

    /// Plays `steps` steps and checks every one against an independent ``Counter``.
    func play(
        _ drill: inout RunningCountDrill,
        steps: Int,
        system: CountingSystem
    ) -> (checks: Int, shuffles: Int, shoeSizes: [Int]) {
        let level = drill.currentLevel
        var counter = Counter(system: system, decks: drill.shoe.decks)
        var sinceCheck: [Card] = []
        var startingCount = counter.runningCount
        var cardsSinceCheck = 0
        var checks = 0
        var shuffles = 0
        var shoeSizes: [Int] = []
        var dealt = 0
        for _ in 0..<steps {
            switch drill.nextStep() {
            case .show(let cards, let duration):
                #expect(duration == level.pace)
                #expect(cards.count <= level.groupSize.upperBound)
                #expect(cards.count >= level.groupSize.lowerBound || drill.shoe.cardsRemaining == 0)
                counter.count(cards)
                sinceCheck += cards
                cardsSinceCheck += cards.count
                dealt += cards.count
            case .shuffle:
                shuffles += 1
                shoeSizes.append(dealt)
                dealt = 0
                counter.reset()
                sinceCheck = []
                startingCount = counter.runningCount
            case .ask(let prompt):
                checks += 1
                #expect(prompt.item == RunningCountDrill.item)
                #expect(prompt.timeLimit == nil)
                #expect(prompt.question == .init(number: checks, cardsSinceCheck: cardsSinceCheck))
                #expect(cardsSinceCheck >= level.checkEvery.lowerBound)
                #expect(cardsSinceCheck <= level.checkEvery.upperBound + level.groupSize.upperBound - 1)
                let evaluation = drill.evaluate(counter.runningCount, to: prompt.question)
                #expect(evaluation.correct)
                #expect(!drill.evaluate(counter.runningCount + 1, to: prompt.question).correct)
                #expect(!drill.evaluate(nil, to: prompt.question).correct)
                let feedback = evaluation.feedback
                #expect(feedback.runningCount == counter.runningCount)
                #expect(feedback.startingCount == startingCount)
                #expect(feedback.review.map(\.card) == sinceCheck)
                var running = startingCount
                for entry in feedback.review {
                    running += system.tag(for: entry.card.rank)
                    #expect(entry.tag == system.tag(for: entry.card.rank))
                    #expect(entry.runningCount == running)
                }
                sinceCheck = []
                startingCount = counter.runningCount
                cardsSinceCheck = 0
            case nil:
                Issue.record("Running count never runs out")
            }
        }
        return (checks, shuffles, shoeSizes)
    }

    @Test("Every level matches Counter through checks and reshuffles", arguments: 1...8)
    func matchesCounter(level: Int) {
        var rules = RuleSet.standard
        rules.decks = 1
        var drill = RunningCountDrill(rules: rules, level: level, seed: UInt64(level))
        let (checks, shuffles, _) = play(&drill, steps: 400, system: .hiLo)
        #expect(checks > 5)
        #expect(shuffles > 2)
    }

    @Test("A six-deck shoe is cut at 75 %")
    func sixDecks() {
        var drill = RunningCountDrill(level: 5, seed: 3)
        #expect(drill.shoe.decks == 6)
        let (_, _, shoeSizes) = play(&drill, steps: 600, system: .hiLo)
        #expect(shoeSizes == [234, 234])
    }

    @Test("Groups stop at the end of a shoe dealt to the last card")
    func fullPenetration() {
        var rules = RuleSet.standard
        rules.decks = 1
        rules.penetration = 1
        var drill = RunningCountDrill(rules: rules, level: 8, seed: 21)
        let (_, shuffles, shoeSizes) = play(&drill, steps: 600, system: .hiLo)
        #expect(shuffles > 5)
        #expect(shoeSizes.allSatisfy { $0 == 52 })
    }

    @Test("Half-point systems count right")
    func halfPoints() {
        var drill = RunningCountDrill(system: halvesSystem, level: 6, seed: 8)
        let (checks, _, _) = play(&drill, steps: 200, system: halvesSystem)
        #expect(checks > 5)
    }

    @Test("A seed replays the same steps")
    func replay() {
        var first = RunningCountDrill(level: 7, seed: 5)
        var second = RunningCountDrill(level: 7, seed: 5)
        #expect((0..<100).map { _ in first.nextStep() } == (0..<100).map { _ in second.nextStep() })
    }

    @Test("A session of ten checks answered right")
    func session() async {
        let session = TrainingSession(
            drill: RunningCountDrill(seed: 4),
            questionLimit: DrillKind.runningCount.questionsPerSession,
            clock: ManualClock().clock
        )
        var counter = Counter(system: .hiLo, decks: 6)
        await session.start()
        var summary: SessionSummary?
        for await event in session.events {
            switch event {
            case .showCards(let cards, _):
                counter.count(cards)
                await session.advance()
            case .shuffled:
                counter.reset()
                await session.advance()
            case .askQuestion:
                await session.submit(counter.runningCount)
            case .answerEvaluated:
                await session.advance()
            case .difficultyChanged:
                break
            case .finished(let result):
                summary = result
            }
        }
        #expect(summary?.records.count == 10)
        #expect(summary?.accuracy == 1)
    }
}
