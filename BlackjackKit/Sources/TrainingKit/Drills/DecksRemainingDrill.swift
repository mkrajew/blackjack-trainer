import BlackjackCore
import Foundation

/// Chapter 3: the discard tray next to the shoe; the answer is decks remaining in half-deck steps (D20 A1).
public struct DecksRemainingDrill: Drill {
    public struct Level: Hashable, Sendable {
        public var timeLimit: Duration
        /// Deck marks along the tray.
        public var showsMarks: Bool
    }

    public struct Question: Hashable, Sendable {
        public var tray: TrayState
        public var showsMarks: Bool
    }

    /// Decks remaining, in half-deck steps.
    public typealias Answer = Double

    public struct Feedback: Hashable, Sendable {
        public var decksRemaining: Double
        public var cardsRemaining: Int
        public var cardsDealt: Int

        public init(tray: TrayState) {
            decksRemaining = tray.decksRemaining
            cardsRemaining = tray.cardsRemaining
            cardsDealt = tray.cardsDealt
        }
    }

    /// D20 A1.
    public static let ladder = [
        Level(timeLimit: .seconds(10), showsMarks: true),
        Level(timeLimit: .seconds(6), showsMarks: true),
        Level(timeLimit: .seconds(6), showsMarks: false),
        Level(timeLimit: .seconds(4), showsMarks: false),
    ]

    /// The answers the picker offers: half a deck to every deck of the shoe.
    public static func choices(decks: Int) -> [Double] {
        (1...(decks * 2)).map { Double($0) / 2 }
    }

    public let kind = DrillKind.decksRemaining
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let rules: RuleSet
    private var generator: SeededGenerator
    private var previous: TrayState?

    public init(rules: RuleSet = .standard, level: Int = 1, seed: UInt64) {
        self.rules = rules
        self.level = level
        self.generator = SeededGenerator(seed: seed)
    }

    public var currentLevel: Level { Self.ladder[level.clamped(to: levels) - 1] }

    public mutating func nextStep() -> DrillStep<Question>? {
        let steps = TrayState.halfDeckSteps(decks: rules.decks, penetration: rules.penetration)
        var tray: TrayState
        repeat {
            tray = TrayState.random(decks: rules.decks, penetration: rules.penetration, using: &generator)
        } while steps.count > 1 && tray.decksRemaining == previous?.decksRemaining
        previous = tray
        let question = Question(tray: tray, showsMarks: currentLevel.showsMarks)
        return .ask(
            DrillPrompt(
                question,
                item: "decks-remaining:\(tray.decksRemaining)",
                timeLimit: TimeLimit(currentLevel.timeLimit)
            ))
    }

    public func evaluate(_ answer: Double?, to question: Question) -> DrillEvaluation<Feedback> {
        let tray = question.tray
        return DrillEvaluation(
            correct: answer == tray.decksRemaining,
            feedback: Feedback(tray: tray)
        )
    }
}
