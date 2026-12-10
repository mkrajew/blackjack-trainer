/// A player's or the dealer's hand: its cards and what has happened to it.
///
/// Totals follow the usual rule: aces count 1, and one ace counts 11 instead when that does not bust the hand, which
/// makes the hand soft.
public struct Hand: Hashable, Sendable {
    public private(set) var cards: [Card]
    /// The hand was made by splitting a pair. Such a hand can never be a blackjack.
    public let isFromSplit: Bool
    /// The bet was doubled and the hand got its one extra card.
    public private(set) var isDoubled = false
    /// The player gave up the hand for half the bet.
    public private(set) var isSurrendered = false

    public init(_ cards: [Card] = [], isFromSplit: Bool = false) {
        self.cards = cards
        self.isFromSplit = isFromSplit
    }

    /// Sum of the card values with every ace counted as 1.
    public var hardTotal: Int { cards.reduce(0) { $0 + $1.rank.value } }

    /// One ace is counted as 11.
    public var isSoft: Bool {
        cards.contains { $0.rank == .ace } && hardTotal + 10 <= 21
    }

    /// The best total: soft if an ace can count 11, otherwise hard.
    public var total: Int { isSoft ? hardTotal + 10 : hardTotal }

    public var isBusted: Bool { hardTotal > 21 }

    /// A two-card 21 that did not come from a split.
    public var isBlackjack: Bool { cards.count == 2 && total == 21 && !isFromSplit }

    /// Two cards of the same rank, or any two ten-valued cards (a king and a jack split like two tens).
    public var isPair: Bool { pairRank != nil }

    /// The rank a strategy chart files this pair under: the shared rank, or ``Rank/ten`` for any two ten-valued
    /// cards. `nil` when the hand is not a pair.
    public var pairRank: Rank? {
        guard cards.count == 2 else { return nil }
        let first = cards[0].rank
        let second = cards[1].rank
        if first.isTenValued && second.isTenValued { return .ten }
        return first == second ? first : nil
    }

    /// A hand made by splitting aces.
    public var isSplitAces: Bool { isFromSplit && cards.first?.rank == .ace }

    /// Takes one more card.
    public mutating func add(_ card: Card) {
        cards.append(card)
    }

    /// Doubles the bet and takes exactly one card.
    public mutating func double(with card: Card) {
        precondition(!isDoubled, "A hand can be doubled only once")
        isDoubled = true
        cards.append(card)
    }

    /// Gives up the hand.
    public mutating func surrender() {
        isSurrendered = true
    }

    /// Splits a pair into two hands of one card each; each then takes a second card.
    public func split() -> (Hand, Hand) {
        precondition(isPair, "Only a pair can be split")
        return (Hand([cards[0]], isFromSplit: true), Hand([cards[1]], isFromSplit: true))
    }
}

extension Hand: CustomStringConvertible {
    public var description: String { cards.map(\.code).joined(separator: " ") }
}
