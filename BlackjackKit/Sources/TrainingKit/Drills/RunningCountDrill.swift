import BlackjackCore
import Foundation

/// Chapter 2's continuous counting: cards from a shoe at the level's pace, alone or in groups, and at random
/// moments the question "What's the running count?". At the table view levels (D22 D1) the dealer and players play
/// rounds from the same shoe, a card at a time, and the check comes after one or more rounds.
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
        /// Cards between two checks; rounds at a table level.
        public var checkEvery: ClosedRange<Int>
        /// The table view (D22 D1): this many players and the dealer play rounds, a card at a time at `pace`.
        public var tablePlayers: Int? = nil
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

    /// D18 C5 and D22 D1.
    public static let ladder = [
        Level(groupSize: 1...1, pace: .seconds(2), checkEvery: 5...10),
        Level(groupSize: 1...1, pace: .milliseconds(1500), checkEvery: 8...15),
        Level(groupSize: 1...1, pace: .seconds(1), checkEvery: 10...20),
        Level(groupSize: 1...1, pace: .milliseconds(750), checkEvery: 10...20),
        Level(groupSize: 1...1, pace: .milliseconds(500), checkEvery: 10...20),
        Level(groupSize: 2...3, pace: .milliseconds(1500), checkEvery: 10...20),
        Level(groupSize: 2...4, pace: .milliseconds(1200), checkEvery: 10...20),
        Level(groupSize: 2...4, pace: .milliseconds(800), checkEvery: 10...20),
        Level(groupSize: 1...1, pace: .milliseconds(800), checkEvery: 1...2, tablePlayers: 3),
        Level(groupSize: 1...1, pace: .milliseconds(600), checkEvery: 1...3, tablePlayers: 3),
    ]

    public static let item = "running-count"

    public let kind = DrillKind.runningCount
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let rules: RuleSet
    public private(set) var shoe: Shoe
    public private(set) var counter: Counter
    private var generator: SeededGenerator
    private var checks = 0
    private var cardsSinceCheck = 0
    private var nextCheck: Int?
    private var startingCount: Double
    /// Basic strategy for the players at a table level; `nil` if the rules have no chart (table levels then deal
    /// like level 8).
    private let advisor: StrategyAdvisor?
    private var table: TableGame?
    private var roundsSinceCheck = 0
    private var nextTableCheck: Int?
    private var review: [ReviewEntry] = []
    /// The strip of the check being answered.
    private var answering = Feedback(runningCount: 0, startingCount: 0, review: [])

    public init(
        rules: RuleSet = .standard,
        system: CountingSystem = .hiLo,
        advisor: StrategyAdvisor? = nil,
        level: Int = 1,
        seed: UInt64
    ) {
        self.level = level
        self.rules = rules
        self.advisor = advisor ?? (try? StrategyAdvisor(rules: rules, countingSystem: nil))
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
        if let step = nextTableStep() { return step }
        let checkAt = nextCheck ?? generator.int(in: currentLevel.checkEvery)
        nextCheck = checkAt
        if cardsSinceCheck >= checkAt { return askCheck() }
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

    /// A step of the table view, or `nil` when the level deals cards in the centre. A level change takes effect
    /// between rounds.
    private mutating func nextTableStep() -> DrillStep<Question>? {
        let players = currentLevel.tablePlayers
        guard let advisor, players != nil || table?.round != nil else {
            if let table {
                shoe = table.shoe
                counter = table.counter
                self.table = nil
            }
            return nil
        }
        var game = table ?? TableGame(rules: rules, shoe: shoe, counter: counter, advisor: advisor)
        while true {
            switch game.step() {
            case .frame(let frame):
                table = game
                for card in frame.cards {
                    counter.count(card)
                    review.append(
                        ReviewEntry(
                            card: card, tag: counter.system.tag(for: card.rank),
                            runningCount: counter.runningCount))
                }
                cardsSinceCheck += frame.cards.count
                let pace = currentLevel.pace
                return .table(frame.snapshot, duration: frame.snapshot.isSettled ? pace * 2 : pace)
            case .roundOver:
                shoe = game.shoe
                table = game
                let checkAt = nextTableCheck ?? generator.int(in: currentLevel.checkEvery)
                nextTableCheck = checkAt
                if roundsSinceCheck >= checkAt {
                    roundsSinceCheck = 0
                    nextTableCheck = nil
                    return askCheck()
                }
                if game.shuffleIfNeeded() {
                    shoe = game.shoe
                    table = game
                    counter.reset()
                    startingCount = counter.runningCount
                    review = []
                    return .shuffle
                }
                guard let players else {
                    table = nil
                    return nil
                }
                game.startRound(spots: players, userSpot: nil, userBet: 1)
                roundsSinceCheck += 1
            case .userInsurance, .userPlay:
                preconditionFailure("The table view has no user spot")
            }
        }
    }

    private mutating func askCheck() -> DrillStep<Question> {
        checks += 1
        answering = Feedback(runningCount: counter.runningCount, startingCount: startingCount, review: review)
        let question = Question(number: checks, cardsSinceCheck: cardsSinceCheck)
        startingCount = counter.runningCount
        review = []
        cardsSinceCheck = 0
        nextCheck = nil
        return .ask(DrillPrompt(question, item: Self.item))
    }

    /// Checks the answer against the count when the check was asked.
    public func evaluate(_ answer: Double?, to question: Question) -> DrillEvaluation<Feedback> {
        DrillEvaluation(correct: answer == answering.runningCount, feedback: answering)
    }
}
