import BlackjackCore

/// A shoe partway through: how many cards went to the discard tray and how many are left. What the user judges
/// decks remaining from.
public struct TrayState: Hashable, Sendable {
    /// Decks the shoe was built from.
    public var decks: Int
    /// Cards still in the shoe.
    public var cardsRemaining: Int

    public init(decks: Int, cardsRemaining: Int) {
        precondition(decks > 0 && (0...decks * Shoe.cardsPerDeck).contains(cardsRemaining), "Impossible shoe")
        self.decks = decks
        self.cardsRemaining = cardsRemaining
    }

    public var totalCards: Int { decks * Shoe.cardsPerDeck }
    /// Cards in the discard tray.
    public var cardsDealt: Int { totalCards - cardsRemaining }
    /// Decks remaining as the app counts them: half-deck steps (D10), from BlackjackCore.
    public var decksRemaining: Double { TrueCount.estimatedDecksRemaining(cardsRemaining: cardsRemaining) }

    /// Cards a generated tray may lie off a half-deck mark, so the right half-deck step is clear by eye.
    static let jitter = 6

    /// Half-deck steps of cards remaining a shoe can show before the cut card: from the cut card (at least one
    /// deck left) to half a deck dealt.
    static func halfDeckSteps(decks: Int, penetration: Double) -> ClosedRange<Int> {
        let lowest = max(2, Int((Double(decks * 2) * (1 - penetration)).rounded(.up)))
        return lowest...max(lowest, decks * 2 - 1)
    }

    /// A tray a few cards off a half-deck mark, between half a deck dealt and the cut card.
    static func random(
        decks: Int,
        penetration: Double,
        using generator: inout some RandomNumberGenerator
    ) -> TrayState {
        let halfDecks = generator.int(in: halfDeckSteps(decks: decks, penetration: penetration))
        let remaining = halfDecks * Shoe.cardsPerDeck / 2 + generator.int(in: -jitter...jitter)
        return TrayState(decks: decks, cardsRemaining: remaining.clamped(to: 1...(decks * Shoe.cardsPerDeck - 1)))
    }
}

/// The steps of a true count: running count ÷ decks remaining, the exact quotient, the floored true count (D16)
/// and, for a bet, the units the ramp gives at that true count.
public struct TrueCountCalculation: Hashable, Sendable {
    public var runningCount: Double
    public var decksRemaining: Double
    public var exact: Double
    public var trueCount: Int
    public var bet: Int?

    /// The calculation with BlackjackCore's ``TrueCount``; `ramp` adds the bet.
    public init(runningCount: Double, decksRemaining: Double, ramp: BetRamp? = nil) {
        let decks = max(decksRemaining, TrueCount.minimumDecksRemaining)
        self.runningCount = runningCount
        self.decksRemaining = decks
        self.exact = TrueCount.exact(runningCount: runningCount, decksRemaining: decks)
        self.trueCount = TrueCount.value(runningCount: runningCount, decksRemaining: decks)
        self.bet = ramp?.units(for: trueCount)
    }
}
