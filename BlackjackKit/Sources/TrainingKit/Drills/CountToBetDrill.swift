import BlackjackCore
import Foundation

/// Chapter 3's chained flow (D20 A4): the user joins a table mid-shoe and is told the running count, one round of
/// cards is dealt, then four answers: the running count, decks remaining, the true count and the bet.
///
/// Every round comes from a real ``Shoe`` with the rules' decks and penetration; ``Counter`` keeps the count. Each
/// step is graded on its own: the running count and decks remaining against the engine, the true count against the
/// user's own running count and decks (through ``TrueCount``), the bet against the user's own true count. A step
/// with no answer passes the engine's value on.
public struct CountToBetDrill: Drill {
    public struct Level: Hashable, Sendable {
        public var cardsPerRound: ClosedRange<Int>
        /// How long each card stays.
        public var pace: Duration
        /// For the decks, true count and bet steps; the running count has none.
        public var stepTimeLimit: Duration
    }

    public enum Step: String, CaseIterable, Codable, Hashable, Sendable {
        case runningCount, decksRemaining, trueCount, bet

        /// The item answers of this step are recorded under.
        public var item: String { "count-to-bet:\(rawValue)" }

        /// The drill that practises this step on its own.
        public var practiceDrill: DrillKind {
            switch self {
            case .runningCount: .runningCount
            case .decksRemaining: .decksRemaining
            case .trueCount: .trueCount
            case .bet: .betting
            }
        }

        public init?(item: String) {
            guard item.hasPrefix("count-to-bet:") else { return nil }
            self.init(rawValue: String(item.dropFirst("count-to-bet:".count)))
        }
    }

    public enum Question: Hashable, Sendable {
        /// The count when the user joined, then the round's cards, shown one at a time at `pace`.
        case runningCount(start: Double, cards: [Card], pace: Duration)
        /// The tray after the round.
        case decksRemaining(TrayState)
        /// The user's running count and decks remaining, to turn into a true count.
        case trueCount(runningCount: Double, decksRemaining: Double)
        /// The user's true count, to bet on.
        case bet(trueCount: Int)

        public var step: Step {
            switch self {
            case .runningCount: .runningCount
            case .decksRemaining: .decksRemaining
            case .trueCount: .trueCount
            case .bet: .bet
            }
        }
    }

    /// The running count, decks remaining or true count, or the bet in units.
    public typealias Answer = Double

    public struct Feedback: Hashable, Sendable {
        public var step: Step
        /// The right answer to this step.
        public var answer: Double
        /// For the running count: the count when the user joined and each card of the round with its tag.
        public var startingCount: Double?
        public var review: [RunningCountDrill.ReviewEntry]
        /// For the decks: the tray.
        public var tray: TrayState?
        /// For the true count and the bet: the whole calculation from the user's running count and decks (with the
        /// bet on the bet step). The bet step's answer is the bet at the true count the question gave, which is the
        /// user's own and may differ from the calculation's.
        public var calculation: TrueCountCalculation?
    }

    /// D20 A4.
    public static let ladder = [
        Level(cardsPerRound: 4...6, pace: .milliseconds(1500), stepTimeLimit: .seconds(10)),
        Level(cardsPerRound: 6...10, pace: .seconds(1), stepTimeLimit: .seconds(7)),
        Level(cardsPerRound: 6...10, pace: .milliseconds(750), stepTimeLimit: .seconds(5)),
    ]

    public let kind = DrillKind.countToBet
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let rules: RuleSet
    public let system: CountingSystem
    public let ramp: BetRamp
    private var generator: SeededGenerator
    private var next = Step.runningCount
    private var round = Round(
        startingCount: 0, review: [], runningCount: 0, tray: TrayState(decks: 1, cardsRemaining: 52))
    private var userRunningCount: Double?
    private var userDecks: Double?
    private var userTrueCount: Int?

    /// A round as the engine dealt it.
    private struct Round: Hashable, Sendable {
        var startingCount: Double
        var review: [RunningCountDrill.ReviewEntry]
        var runningCount: Double
        var tray: TrayState
    }

    public init(
        rules: RuleSet = .standard,
        system: CountingSystem = .hiLo,
        ramp: BetRamp = .standard,
        level: Int = 1,
        seed: UInt64
    ) {
        self.rules = rules
        self.system = system
        self.ramp = ramp
        self.level = level
        self.generator = SeededGenerator(seed: seed)
    }

    public var currentLevel: Level { Self.ladder[level.clamped(to: levels) - 1] }

    public mutating func nextStep() -> DrillStep<Question>? {
        let level = currentLevel
        let limit = TimeLimit(level.stepTimeLimit)
        let step = next
        next = Step.allCases[(Step.allCases.firstIndex(of: step)! + 1) % Step.allCases.count]
        switch step {
        case .runningCount:
            round = dealRound(cards: generator.int(in: level.cardsPerRound))
            userRunningCount = nil
            userDecks = nil
            userTrueCount = nil
            let question = Question.runningCount(
                start: round.startingCount, cards: round.review.map(\.card), pace: level.pace)
            return .ask(DrillPrompt(question, item: step.item))
        case .decksRemaining:
            return .ask(DrillPrompt(.decksRemaining(round.tray), item: step.item, timeLimit: limit))
        case .trueCount:
            let question = Question.trueCount(
                runningCount: userRunningCount ?? round.runningCount,
                decksRemaining: userDecks ?? round.tray.decksRemaining
            )
            return .ask(DrillPrompt(question, item: step.item, timeLimit: limit))
        case .bet:
            let trueCount =
                userTrueCount
                ?? TrueCountCalculation(
                    runningCount: userRunningCount ?? round.runningCount,
                    decksRemaining: userDecks ?? round.tray.decksRemaining
                ).trueCount
            return .ask(DrillPrompt(.bet(trueCount: trueCount), item: step.item, timeLimit: limit))
        }
    }

    /// A fresh shoe dealt to a point a few cards off a half-deck mark once the round is out, so decks remaining
    /// are clear by eye; the cards before the round are counted unseen, then the round's cards one by one.
    private mutating func dealRound(cards roundSize: Int) -> Round {
        var shoe = Shoe(
            decks: rules.decks,
            mode: .cutCard(penetration: rules.penetration),
            generator: SeededGenerator(seed: generator.next())
        )
        var counter = Counter(system: system, decks: rules.decks)
        let target = TrayState.random(decks: rules.decks, penetration: rules.penetration, using: &generator)
        let before = max(0, target.cardsDealt - roundSize)
        for _ in 0..<before {
            guard let card = try? shoe.deal() else { break }
            counter.count(card)
        }
        shoe.endRound()
        let startingCount = counter.runningCount
        var review: [RunningCountDrill.ReviewEntry] = []
        for _ in 0..<roundSize {
            guard let card = try? shoe.deal() else { break }
            counter.count(card)
            review.append(
                RunningCountDrill.ReviewEntry(
                    card: card, tag: system.tag(for: card.rank), runningCount: counter.runningCount))
        }
        shoe.endRound()
        return Round(
            startingCount: startingCount,
            review: review,
            runningCount: counter.runningCount,
            tray: TrayState(decks: rules.decks, cardsRemaining: shoe.cardsRemaining)
        )
    }

    public func evaluate(_ answer: Double?, to question: Question) -> DrillEvaluation<Feedback> {
        var feedback = Feedback(step: question.step, answer: 0, review: [])
        switch question {
        case .runningCount:
            feedback.answer = round.runningCount
            feedback.startingCount = round.startingCount
            feedback.review = round.review
        case .decksRemaining(let tray):
            feedback.answer = tray.decksRemaining
            feedback.tray = tray
        case .trueCount(let runningCount, let decks):
            let calculation = TrueCountCalculation(runningCount: runningCount, decksRemaining: decks)
            feedback.answer = Double(calculation.trueCount)
            feedback.calculation = calculation
        case .bet(let trueCount):
            let calculation = TrueCountCalculation(
                runningCount: userRunningCount ?? round.runningCount,
                decksRemaining: userDecks ?? round.tray.decksRemaining,
                ramp: ramp
            )
            feedback.answer = Double(ramp.units(for: trueCount))
            feedback.calculation = calculation
        }
        return DrillEvaluation(correct: answer == feedback.answer, feedback: feedback)
    }

    /// Keeps the user's answer to pass on to the next step.
    public mutating func answered(_ question: Question, answer: Double?, correct: Bool, at date: Date) {
        guard let answer else { return }
        switch question {
        case .runningCount: userRunningCount = answer
        case .decksRemaining: userDecks = max(answer, TrueCount.minimumDecksRemaining)
        case .trueCount: userTrueCount = Int(answer.rounded(.down))
        case .bet: break
        }
    }
}
