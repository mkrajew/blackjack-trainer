import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Chapter 3: true count and betting")
struct TrueCountDrillsTests {
    // MARK: - Bet ramp

    @Test("The default ramp follows D20 C1")
    func standardRamp() {
        let ramp = BetRamp.standard
        #expect(ramp.isValid)
        #expect((-3...8).map(ramp.units(for:)) == [1, 1, 1, 1, 1, 2, 4, 6, 8, 8, 8, 8])
        #expect(ramp.lastTrueCount == 5)
        #expect(ramp.steps.map(\.trueCount) == [1, 2, 3, 4, 5])
    }

    @Test("A ramp is valid only within 1–20 units and never falling; normalising fixes it")
    func rampValidation() {
        #expect(!BetRamp(units: [2, 1]).isValid)
        #expect(!BetRamp(units: [0, 4]).isValid)
        #expect(!BetRamp(units: [1, 21]).isValid)
        #expect(BetRamp(units: [3, 1, 30, 0]).normalized() == BetRamp(units: [3, 3, 20, 20]))
        #expect(BetRamp(units: [3, 1, 30, 0]).normalized().isValid)
    }

    @Test("A ramp survives JSON, as Settings stores it")
    func rampCodable() throws {
        let data = try JSONEncoder().encode(BetRamp.standard)
        #expect(try JSONDecoder().decode(BetRamp.self, from: data) == .standard)
    }

    // MARK: - Trays and the calculation

    @Test("Generated trays lie a few cards off a half-deck mark, between half a deck dealt and the cut card")
    func trays() {
        var generator = SeededGenerator(seed: 7)
        var seen: Set<Double> = []
        for _ in 0..<2000 {
            let tray = TrayState.random(decks: 6, penetration: 0.75, using: &generator)
            let halfDecks = tray.decksRemaining * 2
            #expect(abs(Double(tray.cardsRemaining) - halfDecks * 26) <= Double(TrayState.jitter))
            #expect(tray.decksRemaining == TrueCount.estimatedDecksRemaining(cardsRemaining: tray.cardsRemaining))
            #expect(tray.cardsDealt >= 26 - TrayState.jitter && tray.cardsDealt <= 234 + TrayState.jitter)
            seen.insert(tray.decksRemaining)
        }
        #expect(seen == Set(stride(from: 1.5, through: 5.5, by: 0.5)))
        // A one-deck shoe still makes a tray.
        let small = TrayState.random(decks: 1, penetration: 0.75, using: &generator)
        #expect((1...51).contains(small.cardsRemaining))
    }

    @Test(
        "The calculation is BlackjackCore's floored true count, negative counts included",
        arguments: [
            (6.0, 3.0, 2), (7, 3, 2), (-1, 3, -1), (-3, 3, -1), (-4, 3, -2), (5, 2.5, 2), (-5, 2.5, -2),
            (-6, 2.5, -3), (0, 4, 0), (3, 0.5, 6), (13, 6, 2),
        ] as [(Double, Double, Int)]
    )
    func calculation(runningCount: Double, decks: Double, trueCount: Int) {
        let calculation = TrueCountCalculation(runningCount: runningCount, decksRemaining: decks, ramp: .standard)
        #expect(calculation.trueCount == trueCount)
        #expect(calculation.trueCount == TrueCount.value(runningCount: runningCount, decksRemaining: decks))
        #expect(calculation.exact == runningCount / decks)
        #expect(calculation.bet == BetRamp.standard.units(for: trueCount))
    }

    @Test("Decks remaining below half a deck count as half a deck")
    func minimumDecks() {
        #expect(TrueCountCalculation(runningCount: 2, decksRemaining: 0).decksRemaining == 0.5)
    }

    // MARK: - Decks remaining

    @Test("Decks remaining: the ladder follows D20 A1, answers come from BlackjackCore")
    func decksRemaining() {
        #expect(DecksRemainingDrill.ladder.map(\.showsMarks) == [true, true, false, false])
        #expect(DecksRemainingDrill.ladder.map(\.timeLimit) == [.seconds(10), .seconds(6), .seconds(6), .seconds(4)])
        #expect(DecksRemainingDrill.choices(decks: 6) == stride(from: 0.5, through: 6, by: 0.5).map { $0 })
        for level in 1...4 {
            var drill = DecksRemainingDrill(level: level, seed: UInt64(level))
            var previous: Double?
            for _ in 0..<50 {
                guard case .ask(let prompt) = drill.nextStep() else {
                    Issue.record("Expected a question")
                    return
                }
                let tray = prompt.question.tray
                let right = TrueCount.estimatedDecksRemaining(cardsRemaining: tray.cardsRemaining)
                #expect(prompt.question.showsMarks == DecksRemainingDrill.ladder[level - 1].showsMarks)
                #expect(prompt.timeLimit == TimeLimit(DecksRemainingDrill.ladder[level - 1].timeLimit))
                #expect(prompt.item == "decks-remaining:\(right)")
                #expect(right != previous)
                previous = right
                #expect(drill.evaluate(right, to: prompt.question).correct)
                #expect(!drill.evaluate(right + 0.5, to: prompt.question).correct)
                #expect(!drill.evaluate(nil, to: prompt.question).correct)
                #expect(drill.evaluate(nil, to: prompt.question).feedback.decksRemaining == right)
            }
        }
    }

    // MARK: - True count

    @Test("True count: the ladder follows D20 A2")
    func trueCountLadder() {
        #expect(
            TrueCountDrill.ladder.map(\.decks) == [
                .number, .number, .tray(marks: true), .tray(marks: false),
                .tray(marks: false),
            ])
        #expect(TrueCountDrill.ladder.map(\.allowsNegative) == [false, true, true, true, true])
        #expect(
            TrueCountDrill.ladder.map(\.timeLimit) == [
                .seconds(10), .seconds(7), .seconds(10), .seconds(7), .seconds(5),
            ])
    }

    @Test("True count: every level matches TrueCount, and negative counts come from P2", arguments: 1...5)
    func trueCount(level: Int) {
        var drill = TrueCountDrill(level: level, seed: UInt64(level) * 31)
        var negatives = 0
        var floorDiffers = 0
        for _ in 0..<300 {
            guard case .ask(let prompt) = drill.nextStep() else {
                Issue.record("Expected a question")
                return
            }
            let question = prompt.question
            let decks = question.decks.decksRemaining
            let right = TrueCount.value(runningCount: question.runningCount, decksRemaining: decks)
            switch (question.decks, TrueCountDrill.ladder[level - 1].decks) {
            case (.given, .number): #expect(prompt.item == "true-count:given")
            case (.tray(_, let marks), .tray(let expected)):
                #expect(marks == expected)
                #expect(prompt.item == "true-count:tray")
            default: Issue.record("Decks shown the wrong way")
            }
            if level == 1 { #expect(question.runningCount >= 1) }
            if question.runningCount < 0 { negatives += 1 }
            // Truncation would give another answer here: floor is what counts (D16).
            let truncated = Int(question.runningCount / decks)
            if truncated != right { floorDiffers += 1 }
            #expect(question.runningCount == question.runningCount.rounded())
            let evaluation = drill.evaluate(Double(right), to: question)
            #expect(evaluation.correct)
            #expect(evaluation.feedback.trueCount == right)
            #expect(evaluation.feedback.exact == question.runningCount / decks)
            #expect(!drill.evaluate(Double(truncated == right ? right + 1 : truncated), to: question).correct)
        }
        if level == 1 { #expect(negatives == 0) } else { #expect(negatives > 0 && floorDiffers > 0) }
    }

    // MARK: - Betting

    @Test("Betting: the ladder follows D20 A3; the answer is the ramp's")
    func betting() {
        #expect(BettingDrill.ladder.map(\.showsRamp) == [true, false, false])
        #expect(BettingDrill.ladder.map(\.timeLimit) == [nil, .seconds(5), .seconds(3)])
        let ramp = BetRamp(units: [1, 3, 5])
        var drill = BettingDrill(ramp: ramp, level: 2, seed: 3)
        var asked: Set<Int> = []
        var previous: Int?
        for _ in 0..<200 {
            guard case .ask(let prompt) = drill.nextStep() else {
                Issue.record("Expected a question")
                return
            }
            let trueCount = prompt.question.trueCount
            #expect(BettingDrill.trueCounts(ramp: ramp).contains(trueCount))
            #expect(trueCount != previous)
            previous = trueCount
            asked.insert(trueCount)
            #expect(prompt.item == "betting:\(trueCount)")
            #expect(prompt.timeLimit == TimeLimit(.seconds(5)))
            #expect(!prompt.question.showsRamp)
            #expect(drill.evaluate(ramp.units(for: trueCount), to: prompt.question).correct)
            #expect(drill.evaluate(nil, to: prompt.question).feedback.units == ramp.units(for: trueCount))
            #expect(!drill.evaluate(99, to: prompt.question).correct)
        }
        #expect(asked == Set(-2...5))
        var first = BettingDrill(level: 1, seed: 3)
        guard case .ask(let prompt) = first.nextStep() else {
            Issue.record("Expected a question")
            return
        }
        #expect(prompt.timeLimit == nil)
        #expect(prompt.question.showsRamp)
    }

    // MARK: - Count to bet

    @Test("Count to bet: the ladder follows D20 A4")
    func countToBetLadder() {
        #expect(CountToBetDrill.ladder.map(\.cardsPerRound) == [4...6, 6...10, 6...10])
        #expect(CountToBetDrill.ladder.map(\.pace) == [.milliseconds(1500), .seconds(1), .milliseconds(750)])
        #expect(CountToBetDrill.ladder.map(\.stepTimeLimit) == [.seconds(10), .seconds(7), .seconds(5)])
        #expect(
            CountToBetDrill.Step.allCases.map(\.item) == [
                "count-to-bet:runningCount", "count-to-bet:decksRemaining", "count-to-bet:trueCount",
                "count-to-bet:bet",
            ])
        #expect(CountToBetDrill.Step.allCases.allSatisfy { CountToBetDrill.Step(item: $0.item) == $0 })
        #expect(CountToBetDrill.Step(item: "running-count") == nil)
    }

    /// Plays rounds answering every step right from an independent ``Counter`` over the cards shown.
    @Test("Count to bet: rounds from a real shoe, every step matches the engine", arguments: 1...3)
    func countToBetRight(level: Int) {
        var drill = CountToBetDrill(level: level, seed: UInt64(level) * 101)
        let limits = CountToBetDrill.ladder[level - 1]
        var startingCounts: Set<Double> = []
        for _ in 0..<40 {
            guard case .ask(let first) = drill.nextStep(),
                case .runningCount(let start, let cards, let pace) = first.question
            else {
                Issue.record("Expected the running count")
                return
            }
            #expect(first.timeLimit == nil)
            #expect(first.item == "count-to-bet:runningCount")
            #expect(limits.cardsPerRound.contains(cards.count))
            #expect(pace == limits.pace)
            startingCounts.insert(start)
            let runningCount = start + cards.reduce(0) { $0 + CountingSystem.hiLo.tag(for: $1.rank) }
            let rc = drill.evaluate(runningCount, to: first.question)
            #expect(rc.correct)
            #expect(rc.feedback.review.map(\.card) == cards)
            #expect(rc.feedback.review.last?.runningCount == runningCount)
            #expect(rc.feedback.startingCount == start)
            drill.answered(first.question, answer: runningCount, correct: true, at: .now)

            guard case .ask(let second) = drill.nextStep(), case .decksRemaining(let tray) = second.question
            else {
                Issue.record("Expected decks remaining")
                return
            }
            #expect(second.timeLimit == TimeLimit(limits.stepTimeLimit))
            let decks = TrueCount.estimatedDecksRemaining(cardsRemaining: tray.cardsRemaining)
            #expect(abs(Double(tray.cardsRemaining) - decks * 52) <= Double(TrayState.jitter))
            #expect(drill.evaluate(decks, to: second.question).correct)
            drill.answered(second.question, answer: decks, correct: true, at: .now)

            guard case .ask(let third) = drill.nextStep(), case .trueCount(let tcRunning, let tcDecks) = third.question
            else {
                Issue.record("Expected the true count")
                return
            }
            #expect(tcRunning == runningCount && tcDecks == decks)
            let trueCount = TrueCount.value(runningCount: runningCount, decksRemaining: decks)
            #expect(drill.evaluate(Double(trueCount), to: third.question).correct)
            drill.answered(third.question, answer: Double(trueCount), correct: true, at: .now)

            guard case .ask(let fourth) = drill.nextStep(), case .bet(let betCount) = fourth.question
            else {
                Issue.record("Expected the bet")
                return
            }
            #expect(betCount == trueCount)
            let bet = drill.evaluate(Double(BetRamp.standard.units(for: trueCount)), to: fourth.question)
            #expect(bet.correct)
            #expect(bet.feedback.calculation?.bet == BetRamp.standard.units(for: trueCount))
            #expect(bet.feedback.calculation?.trueCount == trueCount)
            drill.answered(fourth.question, answer: bet.feedback.answer, correct: true, at: .now)
        }
        #expect(startingCounts.count > 5)
    }

    @Test("Count to bet: later steps build on the user's own answers; a missing answer passes the engine's on")
    func countToBetBuildsOnAnswers() {
        var drill = CountToBetDrill(seed: 5)
        guard case .ask(let first) = drill.nextStep(),
            case .runningCount(let start, let cards, _) = first.question
        else {
            Issue.record("Expected the running count")
            return
        }
        let right = start + cards.reduce(0) { $0 + CountingSystem.hiLo.tag(for: $1.rank) }
        let wrong = right + 7
        #expect(!drill.evaluate(wrong, to: first.question).correct)
        drill.answered(first.question, answer: wrong, correct: false, at: .now)

        guard case .ask(let second) = drill.nextStep(), case .decksRemaining(let tray) = second.question
        else {
            Issue.record("Expected decks remaining")
            return
        }
        drill.answered(second.question, answer: nil, correct: false, at: .now)

        guard case .ask(let third) = drill.nextStep(), case .trueCount(let rc, let decks) = third.question
        else {
            Issue.record("Expected the true count")
            return
        }
        #expect(rc == wrong)
        #expect(decks == tray.decksRemaining)
        let ownTrueCount = TrueCount.value(runningCount: wrong, decksRemaining: decks)
        let evaluation = drill.evaluate(Double(ownTrueCount), to: third.question)
        #expect(evaluation.correct)
        #expect(evaluation.feedback.calculation == TrueCountCalculation(runningCount: wrong, decksRemaining: decks))
        let typed = ownTrueCount - 1
        drill.answered(third.question, answer: Double(typed), correct: false, at: .now)

        guard case .ask(let fourth) = drill.nextStep(), case .bet(let trueCount) = fourth.question
        else {
            Issue.record("Expected the bet")
            return
        }
        #expect(trueCount == typed)
        let bet = drill.evaluate(Double(BetRamp.standard.units(for: typed)), to: fourth.question)
        #expect(bet.correct)
        #expect(bet.feedback.calculation?.trueCount == ownTrueCount)

        // The next round starts fresh.
        drill.answered(fourth.question, answer: nil, correct: false, at: .now)
        guard case .ask(let next) = drill.nextStep(), case .runningCount = next.question
        else {
            Issue.record("Expected a new round")
            return
        }
    }

    @Test("Count to bet: a seed replays the same rounds")
    func countToBetSeed() {
        var a = CountToBetDrill(level: 2, seed: 9)
        var b = CountToBetDrill(level: 2, seed: 9)
        for _ in 0..<12 { #expect(a.nextStep() == b.nextStep()) }
    }

    // MARK: - Exam

    @Test("The chapter 3 exam is 8 rounds without feedback; a session answered right passes")
    func exam() async throws {
        let curriculum = try Curriculum.builtIn()
        let chapter = try #require(curriculum.chapter("true-count-and-betting"))
        let exam = try #require(chapter.exam)
        let clock = ManualClock()
        let session = exam.session(exam.countToBet(seed: 1), clock: clock.clock)
        var summary: SessionSummary?
        var answers: [CountToBetDrill.Step: Double] = [:]
        var start = 0.0
        var cards: [Card] = []
        #expect(await session.start())
        for await event in session.events {
            switch event {
            case .askQuestion(let prompt):
                #expect(prompt.question.step == CountToBetDrill.Step(item: prompt.item))
                clock.advance(by: .seconds(1))
                let answer: Double
                switch prompt.question {
                case .runningCount(let s, let c, _):
                    start = s
                    cards = c
                    answer = start + cards.reduce(0) { $0 + CountingSystem.hiLo.tag(for: $1.rank) }
                case .decksRemaining(let tray): answer = tray.decksRemaining
                case .trueCount(let rc, let decks):
                    answer = Double(TrueCount.value(runningCount: rc, decksRemaining: decks))
                case .bet(let trueCount): answer = Double(BetRamp.standard.units(for: trueCount))
                }
                answers[prompt.question.step] = answer
                await session.submit(answer)
            case .answerEvaluated(let result):
                #expect(result.feedback == nil)
                await session.advance()
            case .finished(let finished):
                summary = finished
            default:
                await session.advance()
            }
        }
        let result = exam.grade(try #require(summary), chapter: chapter.id, date: .now)
        #expect(result.questions == 32)
        #expect(result.correct == 32)
        #expect(result.passed)
    }

    @Test("Exam review: count to bet mistakes point to the drill of the first missed step")
    func examReview() {
        let mistakes = [
            CountToBetDrill.Step.trueCount.item, CountToBetDrill.Step.bet.item, CountToBetDrill.Step.trueCount.item,
        ]
        let result = ExamResult(
            chapter: "true-count-and-betting", passed: false, correct: 29, questions: 32, date: .now,
            mistakes: mistakes)
        let review = ExamReview(result: result, situations: [])
        #expect(review.areas == [.countToBet(.trueCount, missed: 2), .countToBet(.bet, missed: 1)])
        #expect(review.practice == PracticeSetup(drill: .trueCount))
    }
}
