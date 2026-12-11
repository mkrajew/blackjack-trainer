import BlackjackCore
import Foundation

/// Chapter 3: a running count and the decks remaining, given as a number or shown as the discard tray; the answer
/// is the true count, floored (D16, D20 A2).
public struct TrueCountDrill: Drill {
    public struct Level: Hashable, Sendable {
        public var timeLimit: Duration
        /// Where the decks remaining come from.
        public var decks: DecksShown
        /// Negative running counts too.
        public var allowsNegative: Bool
    }

    public enum DecksShown: Hashable, Sendable {
        case number
        case tray(marks: Bool)
    }

    public enum Decks: Hashable, Sendable {
        /// Decks remaining given as a number.
        case given(Double)
        /// Decks remaining read from the discard tray.
        case tray(TrayState, marks: Bool)

        public var decksRemaining: Double {
            switch self {
            case .given(let decks): decks
            case .tray(let tray, _): tray.decksRemaining
            }
        }
    }

    public struct Question: Hashable, Sendable {
        public var runningCount: Double
        public var decks: Decks
    }

    /// The true count (a whole number).
    public typealias Answer = Double
    public typealias Feedback = TrueCountCalculation

    /// D20 A2.
    public static let ladder = [
        Level(timeLimit: .seconds(10), decks: .number, allowsNegative: false),
        Level(timeLimit: .seconds(7), decks: .number, allowsNegative: true),
        Level(timeLimit: .seconds(10), decks: .tray(marks: true), allowsNegative: true),
        Level(timeLimit: .seconds(7), decks: .tray(marks: false), allowsNegative: true),
        Level(timeLimit: .seconds(5), decks: .tray(marks: false), allowsNegative: true),
    ]

    /// True counts the questions aim at, before the fraction is added.
    static let targets = -4...6

    public let kind = DrillKind.trueCount
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let rules: RuleSet
    private var generator: SeededGenerator

    public init(rules: RuleSet = .standard, level: Int = 1, seed: UInt64) {
        self.rules = rules
        self.level = level
        self.generator = SeededGenerator(seed: seed)
    }

    public var currentLevel: Level { Self.ladder[level.clamped(to: levels) - 1] }

    public mutating func nextStep() -> DrillStep<Question>? {
        let level = currentLevel
        let tray = TrayState.random(decks: rules.decks, penetration: rules.penetration, using: &generator)
        let decks: Decks =
            switch level.decks {
            case .number: .given(tray.decksRemaining)
            case .tray(let marks): .tray(tray, marks: marks)
            }
        let target = generator.int(in: level.allowsNegative ? Self.targets : 0...Self.targets.upperBound)
        let fraction = Double(generator.int(in: 0...9)) / 10
        var runningCount = ((Double(target) + fraction) * decks.decksRemaining).rounded()
        if !level.allowsNegative { runningCount = max(runningCount, 1) }
        let question = Question(runningCount: runningCount, decks: decks)
        let item = if case .given = decks { "true-count:given" } else { "true-count:tray" }
        return .ask(DrillPrompt(question, item: item, timeLimit: TimeLimit(level.timeLimit)))
    }

    public func evaluate(_ answer: Double?, to question: Question) -> DrillEvaluation<Feedback> {
        let calculation = TrueCountCalculation(
            runningCount: question.runningCount, decksRemaining: question.decks.decksRemaining)
        return DrillEvaluation(correct: answer == Double(calculation.trueCount), feedback: calculation)
    }
}
