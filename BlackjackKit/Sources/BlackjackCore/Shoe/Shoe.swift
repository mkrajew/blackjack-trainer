/// The cards a dealer deals from: one or more decks, shuffled with an injected random number generator.
///
/// Cards move from the shoe to the table (``inPlay``) when dealt, and from the table to the discard tray
/// (``discards``) when a round ends. In ``Mode/cutCard(penetration:)`` mode the dealer reshuffles once the cut card
/// has come out; in ``Mode/continuousShuffle`` mode (a continuous shuffling machine) the cards of each round go
/// straight back into the machine, so the shoe never runs down and counting gains nothing.
public struct Shoe: Sendable {
    /// How used cards return to the shoe.
    public enum Mode: Hashable, Sendable {
        /// A dealing shoe with a cut card placed after `penetration` (0–1) of the cards. Used cards wait in the
        /// discard tray until the shuffle.
        case cutCard(penetration: Double)
        /// A continuous shuffling machine: the cards of each finished round are mixed back in at once.
        case continuousShuffle
    }

    public enum Error: Swift.Error, Hashable, Sendable {
        /// Every card has been dealt.
        case empty
    }

    public static let cardsPerDeck = 52

    /// Number of decks the shoe was built from.
    public let decks: Int
    public let mode: Mode
    /// Cards dealt since the last round ended, in the order they were dealt.
    public private(set) var inPlay: [Card] = []
    /// Cards from finished rounds, in the order they were dealt. Always empty in continuous shuffle mode.
    public private(set) var discards: [Card] = []

    /// Undealt cards; the next card is the last element.
    private var undealt: [Card]
    private var generator: any RandomNumberGenerator & Sendable

    /// A shuffled shoe of `decks` full decks.
    /// - Parameter generator: source of randomness; pass a ``SeededGenerator`` with a fixed seed for a reproducible
    ///   shoe.
    public init(
        decks: Int,
        mode: Mode = .cutCard(penetration: 0.75),
        generator: some RandomNumberGenerator & Sendable = SeededGenerator.random()
    ) {
        precondition(decks > 0, "A shoe needs at least one deck")
        Self.validate(mode)
        self.decks = decks
        self.mode = mode
        self.generator = generator
        self.undealt = Array((0..<decks).map { _ in Card.deck }.joined())
        shuffle()
    }

    /// A shoe that deals `cards` in the given order, for tests, lesson demos and replays. It is not shuffled until
    /// ``shuffle()`` is called.
    public init(
        stacked cards: [Card],
        mode: Mode = .cutCard(penetration: 1),
        generator: some RandomNumberGenerator & Sendable = SeededGenerator(seed: 0)
    ) {
        Self.validate(mode)
        self.decks = max(1, (cards.count + Self.cardsPerDeck - 1) / Self.cardsPerDeck)
        self.mode = mode
        self.generator = generator
        self.undealt = cards.reversed()
    }

    /// All cards that belong to this shoe: undealt, in play and discarded.
    public var totalCards: Int { undealt.count + inPlay.count + discards.count }

    /// Cards still in the shoe.
    public var cardsRemaining: Int { undealt.count }

    /// Cards out of the shoe since the last shuffle (in play and in the discard tray).
    public var cardsDealt: Int { inPlay.count + discards.count }

    /// Decks still in the shoe, exactly. A player estimates this; see the true count.
    public var decksRemaining: Double { Double(cardsRemaining) / Double(Self.cardsPerDeck) }

    /// After how many dealt cards the cut card comes out, or `nil` for a continuous shuffling machine.
    public var cutCardPosition: Int? {
        guard case .cutCard(let penetration) = mode else { return nil }
        let position = Int((Double(totalCards) * penetration).rounded())
        return min(max(position, 1), totalCards)
    }

    /// The cut card has come out: shuffle before the next round.
    public var needsShuffle: Bool {
        guard let cutCardPosition else { return false }
        return cardsDealt >= cutCardPosition
    }

    /// Deals the next card onto the table.
    public mutating func deal() throws(Error) -> Card {
        guard let card = undealt.popLast() else { throw .empty }
        inPlay.append(card)
        return card
    }

    /// Clears the table after a round: the cards go to the discard tray, or back into the machine and are mixed in
    /// with the undealt cards in continuous shuffle mode.
    public mutating func endRound() {
        switch mode {
        case .cutCard:
            discards.append(contentsOf: inPlay)
        case .continuousShuffle:
            undealt.append(contentsOf: inPlay)
            undealt.reproducibleShuffle(using: &generator)
        }
        inPlay.removeAll()
    }

    /// Gathers every card, including any still on the table, and shuffles them. Call it between rounds.
    public mutating func shuffle() {
        undealt.append(contentsOf: inPlay)
        undealt.append(contentsOf: discards)
        inPlay.removeAll()
        discards.removeAll()
        undealt.reproducibleShuffle(using: &generator)
    }

    private static func validate(_ mode: Mode) {
        if case .cutCard(let penetration) = mode {
            precondition(penetration > 0 && penetration <= 1, "Penetration must be in (0, 1]")
        }
    }
}
