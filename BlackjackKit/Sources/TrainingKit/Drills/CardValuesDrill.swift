import BlackjackCore
import Foundation

/// Chapter 2's first drill: one card at a time; the answer is its tag in the counting system (+1, 0 or −1 in
/// Hi-Lo).
///
/// Cards come from a shuffled deck, so ranks appear as often as in a shoe. A missed rank comes back after a few
/// other cards (D18 B4). Any ``CountingSystem`` works: the choices are its distinct tags. The level sets the time
/// limit (D18 C3).
public struct CardValuesDrill: Drill {
    public struct Question: Hashable, Sendable {
        public var card: Card
        /// The system's distinct tags, highest first: the answer buttons.
        public var choices: [Double]
    }

    public typealias Answer = Double

    public struct Feedback: Hashable, Sendable {
        public var tag: Double
    }

    /// D18 C3: 5, 3, 2, 1.5 and 1 s per card.
    public static let ladder: [Duration] = [.seconds(5), .seconds(3), .seconds(2), .milliseconds(1500), .seconds(1)]

    public let kind = DrillKind.hiLoValues
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let system: CountingSystem
    public let choices: [Double]
    private let retryGap: ClosedRange<Int>
    private var generator: SeededGenerator
    private var deck: [Card] = []
    private var served = 0
    /// Missed ranks and the number of the first card each may come back as.
    private var retries: [(rank: Rank, eligibleAt: Int)] = []

    public init(system: CountingSystem = .hiLo, level: Int = 1, retryGap: ClosedRange<Int> = 3...5, seed: UInt64) {
        self.system = system
        self.level = level
        self.retryGap = retryGap
        self.choices = Set(Rank.allCases.map(system.tag(for:))).sorted(by: >)
        self.generator = SeededGenerator(seed: seed)
    }

    /// The item a card trains: the system and the rank, e.g. `hi-lo:5`.
    public func item(for rank: Rank) -> String { "\(system.id):\(rank.code)" }

    public mutating func nextStep() -> DrillStep<Question>? {
        served += 1
        let card: Card
        if let index = retries.firstIndex(where: { $0.eligibleAt <= served }) {
            card = Card(retries.remove(at: index).rank, generator.pick(Suit.allCases))
        } else {
            if deck.isEmpty { deck = generator.shuffled(Card.deck) }
            card = deck.removeLast()
        }
        let timeLimit = TimeLimit(Self.ladder[level.clamped(to: levels) - 1])
        return .ask(
            DrillPrompt(Question(card: card, choices: choices), item: item(for: card.rank), timeLimit: timeLimit))
    }

    public func evaluate(_ answer: Double?, to question: Question) -> DrillEvaluation<Feedback> {
        let tag = system.tag(for: question.card.rank)
        return DrillEvaluation(correct: answer == tag, feedback: Feedback(tag: tag))
    }

    public mutating func answered(_ question: Question, correct: Bool, at date: Date) {
        guard !correct else { return }
        retries.append((question.card.rank, served + generator.int(in: retryGap) + 1))
    }
}
