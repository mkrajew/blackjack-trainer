import BlackjackCore
import Foundation

/// Chapter 3: a true count; the answer is the bet in units from the user's bet ramp (D20 A3).
public struct BettingDrill: Drill {
    public struct Level: Hashable, Sendable {
        /// `nil` for no limit.
        public var timeLimit: Duration?
        /// The ramp shown as a hint.
        public var showsRamp: Bool
    }

    public struct Question: Hashable, Sendable {
        public var trueCount: Int
        public var showsRamp: Bool
    }

    /// Units.
    public typealias Answer = Int

    public struct Feedback: Hashable, Sendable {
        public var trueCount: Int
        public var units: Int
    }

    /// D20 A3.
    public static let ladder = [
        Level(timeLimit: nil, showsRamp: true),
        Level(timeLimit: .seconds(5), showsRamp: false),
        Level(timeLimit: .seconds(3), showsRamp: false),
    ]

    /// True counts asked: a little below the ramp's first step to a little above its last.
    public static func trueCounts(ramp: BetRamp) -> ClosedRange<Int> {
        (BetRamp.firstTrueCount - 3)...(ramp.lastTrueCount + 2)
    }

    public let kind = DrillKind.betting
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let ramp: BetRamp
    private var generator: SeededGenerator
    private var previous: Int?

    public init(ramp: BetRamp = .standard, level: Int = 1, seed: UInt64) {
        self.ramp = ramp
        self.level = level
        self.generator = SeededGenerator(seed: seed)
    }

    public var currentLevel: Level { Self.ladder[level.clamped(to: levels) - 1] }

    public mutating func nextStep() -> DrillStep<Question>? {
        var trueCount: Int
        repeat {
            trueCount = generator.int(in: Self.trueCounts(ramp: ramp))
        } while trueCount == previous
        previous = trueCount
        let level = currentLevel
        return .ask(
            DrillPrompt(
                Question(trueCount: trueCount, showsRamp: level.showsRamp),
                item: "betting:\(trueCount)",
                timeLimit: level.timeLimit.map { TimeLimit($0) }
            ))
    }

    public func evaluate(_ answer: Int?, to question: Question) -> DrillEvaluation<Feedback> {
        let units = ramp.units(for: question.trueCount)
        return DrillEvaluation(
            correct: answer == units,
            feedback: Feedback(trueCount: question.trueCount, units: units)
        )
    }
}
