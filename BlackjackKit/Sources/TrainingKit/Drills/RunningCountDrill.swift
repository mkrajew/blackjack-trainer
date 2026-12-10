import BlackjackCore
import Foundation

/// Chapter 2's continuous counting: cards from a shoe at the level's pace, alone or in groups, and at random
/// moments the question "What's the running count?".
///
/// Cards come from a ``Shoe`` with the rules' decks and penetration; ``Counter`` keeps the count. When the cut card
/// comes out the shoe is shuffled, the count starts again and a ``DrillStep/shuffle`` step tells the presenter. A
/// check has no time limit (D18 C5). The feedback carries the review strip: every card since the previous check
/// with its tag and the running count after it.
public struct RunningCountDrill: Drill {
    public struct Level: Hashable, Sendable {
        /// Cards shown at once.
        public var groupSize: ClosedRange<Int>
        /// How long each card or group stays.
        public var pace: Duration
        /// Cards between two checks.
        public var checkEvery: ClosedRange<Int>
    }

    public struct Question: Hashable, Sendable {
        /// Checks asked so far in this session, this one included.
        public var number: Int
        /// Cards shown since the previous check.
        public var cardsSinceCheck: Int
    }

    public typealias Answer = Double

    public struct ReviewEntry: Hashable, Sendable {
        public var card: Card
        public var tag: Double
        /// The running count after this card.
        public var runningCount: Double

        public init(card: Card, tag: Double, runningCount: Double) {
            self.card = card
            self.tag = tag
            self.runningCount = runningCount
        }
    }

    public struct Feedback: Hashable, Sendable {
        public var runningCount: Double
        /// The count the strip starts from: the count at the previous check, or the initial count after a shuffle.
        public var startingCount: Double
        public var review: [ReviewEntry]
    }

    /// D18 C5.
    public static let ladder = [
        Level(groupSize: 1...1, pace: .seconds(2), checkEvery: 5...10),
        Level(groupSize: 1...1, pace: .milliseconds(1500), checkEvery: 8...15),
        Level(groupSize: 1...1, pace: .seconds(1), checkEvery: 10...20),
        Level(groupSize: 1...1, pace: .milliseconds(750), checkEvery: 10...20),
        Level(groupSize: 1...1, pace: .milliseconds(500), checkEvery: 10...20),
        Level(groupSize: 2...3, pace: .milliseconds(1500), checkEvery: 10...20),
        Level(groupSize: 2...4, pace: .milliseconds(1200), checkEvery: 10...20),
        Level(groupSize: 2...4, pace: .milliseconds(800), checkEvery: 10...20),
    ]

    public static let item = "running-count"

    public let kind = DrillKind.runningCount
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public private(set) var shoe: Shoe
    public private(set) var counter: Counter
    private var generator: SeededGenerator
    private var checks = 0
    private var cardsSinceCheck = 0
    private var nextCheck: Int?
    private var startingCount: Double
    private var review: [ReviewEntry] = []
    /// The strip of the check being answered.
    private var answering = Feedback(runningCount: 0, startingCount: 0, review: [])

    public init(rules: RuleSet = .standard, system: CountingSystem = .hiLo, level: Int = 1, seed: UInt64) {
        self.level = level
        self.shoe = Shoe(
            decks: rules.decks,
            mode: .cutCard(penetration: rules.penetration),
            generator: SeededGenerator(seed: seed)
        )
        self.counter = Counter(system: system, decks: rules.decks)
        self.startingCount = counter.runningCount
        self.generator = SeededGenerator(seed: ~seed)
    }

    public var currentLevel: Level { Self.ladder[level.clamped(to: levels) - 1] }

    public mutating func nextStep() -> DrillStep<Question>? {
        let checkAt = nextCheck ?? generator.int(in: currentLevel.checkEvery)
        nextCheck = checkAt
        if cardsSinceCheck >= checkAt {
            checks += 1
            answering = Feedback(runningCount: counter.runningCount, startingCount: startingCount, review: review)
            let question = Question(number: checks, cardsSinceCheck: cardsSinceCheck)
            startingCount = counter.runningCount
            review = []
            cardsSinceCheck = 0
            nextCheck = nil
            return .ask(DrillPrompt(question, item: Self.item))
        }
        if shoe.needsShuffle {
            shoe.shuffle()
            counter.reset()
            startingCount = counter.runningCount
            review = []
            return .shuffle
        }
        let size = min(generator.int(in: currentLevel.groupSize), shoe.cardsRemaining)
        let cards = (0..<size).compactMap { _ in try? shoe.deal() }
        shoe.endRound()
        for card in cards {
            counter.count(card)
            review.append(
                ReviewEntry(card: card, tag: counter.system.tag(for: card.rank), runningCount: counter.runningCount))
        }
        cardsSinceCheck += cards.count
        return .show(cards, duration: currentLevel.pace)
    }

    /// Checks the answer against the count when the check was asked.
    public func evaluate(_ answer: Double?, to question: Question) -> DrillEvaluation<Feedback> {
        DrillEvaluation(correct: answer == answering.runningCount, feedback: answering)
    }
}
