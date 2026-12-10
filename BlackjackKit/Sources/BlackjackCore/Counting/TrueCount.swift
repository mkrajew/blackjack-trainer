/// Converts a running count to a true count, the one way the whole app does it (D10, D16).
///
/// Decks remaining are estimated in half-deck steps, as a player judges them from the discard tray. The result is
/// **floored**: a true count of n means n ≤ running count ÷ decks remaining < n + 1, below zero too. That is the
/// convention of the index reference, *Blackjack Attack* (pp. 92 and 171–172), and it makes "true count ≥ index"
/// the same as comparing the exact true count with the index.
public enum TrueCount {
    /// Smallest estimate of decks remaining; a player never divides by less than half a deck.
    public static let minimumDecksRemaining = 0.5

    /// Decks remaining rounded to the nearest half deck (halfway cases round up), at least half a deck.
    public static func estimatedDecksRemaining(cardsRemaining: Int) -> Double {
        let halfDecks = (Double(cardsRemaining) / 26).rounded(.toNearestOrAwayFromZero)
        return max(halfDecks / 2, minimumDecksRemaining)
    }

    /// Running count ÷ decks remaining, unrounded.
    public static func exact(runningCount: Double, decksRemaining: Double) -> Double {
        precondition(decksRemaining > 0, "Decks remaining must be positive")
        return runningCount / decksRemaining
    }

    /// The true count as the app uses it: running count ÷ decks remaining, floored.
    public static func value(runningCount: Double, decksRemaining: Double) -> Int {
        Int(exact(runningCount: runningCount, decksRemaining: decksRemaining).rounded(.down))
    }

    /// The true count for a shoe with `cardsRemaining` undealt cards, with decks remaining estimated in half-deck
    /// steps.
    public static func value(runningCount: Double, cardsRemaining: Int) -> Int {
        value(runningCount: runningCount, decksRemaining: estimatedDecksRemaining(cardsRemaining: cardsRemaining))
    }
}
