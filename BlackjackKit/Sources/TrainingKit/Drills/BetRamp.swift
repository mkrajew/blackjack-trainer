/// How many betting units to bet at each true count (D20 C1). Units only: the app never deals with money.
///
/// ``units`` holds one step per true count from +1 up: the first step applies at +1 and below, the last one at its
/// true count and above.
public struct BetRamp: Hashable, Sendable, Codable {
    /// The true count of the first step; every lower true count bets the same.
    public static let firstTrueCount = 1
    /// What one step may bet.
    public static let unitRange = 1...20

    /// Units per step: true count ≤ +1, +2, … and the last step's true count or more.
    public var units: [Int]

    public init(units: [Int]) {
        precondition(!units.isEmpty, "A bet ramp needs at least one step")
        self.units = units
    }

    /// D20 C1: ≤ +1 → 1, +2 → 2, +3 → 4, +4 → 6, ≥ +5 → 8.
    public static let standard = BetRamp(units: [1, 2, 4, 6, 8])

    /// The true count of the last step, which applies at that count and above.
    public var lastTrueCount: Int { Self.firstTrueCount + units.count - 1 }

    /// The bet at a true count.
    public func units(for trueCount: Int) -> Int {
        units[(trueCount - Self.firstTrueCount).clamped(to: 0...(units.count - 1))]
    }

    /// The true count of each step with its bet.
    public var steps: [(trueCount: Int, units: Int)] {
        units.enumerated().map { (Self.firstTrueCount + $0.offset, $0.element) }
    }

    /// Every step within ``unitRange`` and never below the step before it.
    public var isValid: Bool {
        units.allSatisfy(Self.unitRange.contains) && zip(units, units.dropFirst()).allSatisfy { $0 <= $1 }
    }

    /// The ramp made valid: each step kept in ``unitRange`` and raised to the step before it.
    public func normalized() -> BetRamp {
        var result: [Int] = []
        for value in units {
            result.append(max(value.clamped(to: Self.unitRange), result.last ?? Self.unitRange.lowerBound))
        }
        return BetRamp(units: result)
    }
}
