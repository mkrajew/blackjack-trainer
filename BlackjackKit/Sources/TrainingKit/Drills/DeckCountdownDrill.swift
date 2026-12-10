import BlackjackCore
import Foundation

/// Chapter 2's countdown: the user flips one shuffled deck card by card and gives the result against the clock.
///
/// The time runs from the first card to the answer (``TimeLimit/Start/firstCard``). At the top levels one card is
/// taken out unseen and the answer is its group, which only a correct count reveals (D18 C6). For the chapter 2
/// exam, `checks` running count questions come at random points; the clock pauses for them (D18 E4). The drill is
/// one deck: after the final question it has no more steps.
public struct DeckCountdownDrill: Drill {
    public struct Level: Hashable, Sendable {
        public var timeLimit: Duration
        public var hidesCard: Bool
    }

    /// Where a card's tag puts it: low cards raise the count, high cards lower it.
    public enum CardGroup: String, CaseIterable, Codable, Hashable, Sendable {
        case low, neutral, high

        public init(tag: Double) {
            self = tag > 0 ? .low : tag < 0 ? .high : .neutral
        }
    }

    public enum Question: Hashable, Sendable {
        /// A running count check partway through the deck.
        case check(cardsSeen: Int)
        /// The running count after the whole deck.
        case runningCount
        /// The group of the card that was never shown.
        case hiddenCardGroup
    }

    public enum Answer: Hashable, Sendable {
        case count(Double)
        case group(CardGroup)
    }

    public struct Feedback: Hashable, Sendable {
        /// The running count when the question was asked.
        public var runningCount: Double
        /// The card that was never shown, revealed with the final answer.
        public var hiddenCard: Card?
    }

    /// D18 C6: 60, 45, 35 and 30 s for the deck; then 30 and 25 s with one card hidden.
    public static let ladder = [
        Level(timeLimit: .seconds(60), hidesCard: false),
        Level(timeLimit: .seconds(45), hidesCard: false),
        Level(timeLimit: .seconds(35), hidesCard: false),
        Level(timeLimit: .seconds(30), hidesCard: false),
        Level(timeLimit: .seconds(30), hidesCard: true),
        Level(timeLimit: .seconds(25), hidesCard: true),
    ]

    public static let checkItem = "deck-countdown:check"
    public static let countItem = "deck-countdown:count"
    public static let hiddenCardItem = "deck-countdown:hidden-card"

    public let kind = DrillKind.deckCountdown
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let checks: Int
    public private(set) var counter: Counter
    private var generator: SeededGenerator
    private var cards: [Card]?
    private var hiddenCard: Card?
    private var checkPoints: Set<Int> = []
    private var shown = 0
    private var finalAsked = false

    /// - Parameter checks: Running count questions at random points of the deck (the chapter 2 exam asks 2).
    public init(system: CountingSystem = .hiLo, level: Int = 1, checks: Int = 0, seed: UInt64) {
        self.level = level
        self.checks = checks
        self.counter = Counter(system: system, decks: 1)
        self.generator = SeededGenerator(seed: seed)
    }

    public var currentLevel: Level { Self.ladder[level.clamped(to: levels) - 1] }

    public mutating func nextStep() -> DrillStep<Question>? {
        let deck = cards ?? prepareDeck()
        if checkPoints.remove(shown) != nil {
            return .ask(DrillPrompt(.check(cardsSeen: shown), item: Self.checkItem))
        }
        if shown < deck.count {
            let card = deck[shown]
            shown += 1
            counter.count(card)
            return .show([card], duration: nil)
        }
        guard !finalAsked else { return nil }
        finalAsked = true
        let timeLimit = TimeLimit(currentLevel.timeLimit, from: .firstCard)
        return hiddenCard == nil
            ? .ask(DrillPrompt(.runningCount, item: Self.countItem, timeLimit: timeLimit))
            : .ask(DrillPrompt(.hiddenCardGroup, item: Self.hiddenCardItem, timeLimit: timeLimit))
    }

    /// Shuffles the deck for the current level: one card out unseen at the top levels, check points spread at
    /// random between the first and the last card.
    private mutating func prepareDeck() -> [Card] {
        var deck = generator.shuffled(Card.deck)
        if currentLevel.hidesCard { hiddenCard = deck.removeLast() }
        checkPoints = Set(generator.shuffled(Array(1..<deck.count)).prefix(checks))
        cards = deck
        return deck
    }

    public func evaluate(_ answer: Answer?, to question: Question) -> DrillEvaluation<Feedback> {
        let right: Answer =
            switch question {
            case .check, .runningCount: .count(counter.runningCount)
            case .hiddenCardGroup: .group(CardGroup(tag: counter.system.tag(for: hiddenCard!.rank)))
            }
        let feedback = Feedback(
            runningCount: counter.runningCount,
            hiddenCard: question == .hiddenCardGroup ? hiddenCard : nil
        )
        return DrillEvaluation(correct: answer == right, feedback: feedback)
    }
}
