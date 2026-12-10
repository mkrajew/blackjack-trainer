/// Keeps the running count (and any side counts) of the cards seen since the last shuffle.
public struct Counter: Hashable, Sendable {
    public let system: CountingSystem
    /// Decks in the shoe; unbalanced systems start from a running count that depends on it.
    public let decks: Int
    public private(set) var runningCount: Double
    public private(set) var cardsSeen = 0
    /// Cards seen per side count id.
    public private(set) var sideCounts: [String: Int]

    public init(system: CountingSystem, decks: Int) {
        self.system = system
        self.decks = decks
        self.runningCount = system.initialRunningCount(decks: decks)
        self.sideCounts = Dictionary(uniqueKeysWithValues: system.sideCounts.map { ($0.id, 0) })
    }

    /// Counts one card.
    public mutating func count(_ card: Card) {
        runningCount += system.tag(for: card.rank)
        cardsSeen += 1
        for side in system.sideCounts where side.ranks.contains(card.rank) {
            sideCounts[side.id, default: 0] += 1
        }
    }

    /// Counts cards in order.
    public mutating func count(_ cards: some Sequence<Card>) {
        for card in cards {
            count(card)
        }
    }

    /// Starts over after a shuffle.
    public mutating func reset() {
        self = Counter(system: system, decks: decks)
    }
}
