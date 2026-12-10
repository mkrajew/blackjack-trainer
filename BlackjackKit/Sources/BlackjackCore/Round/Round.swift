/// One round of blackjack from the deal to the payout, for the casino table and for simulations.
///
/// Create a round with the bets of each spot (left to right) and a shoe; the round deals at once. If the dealer shows
/// an ace in a hole-card game, the round first waits for ``resolveInsurance(taking:)``. Then the player acts on each
/// hand in turn with ``perform(_:)``; ``allowedActions`` lists what the rules allow right now. When the last hand is
/// done the dealer plays and every hand is settled. Take the shoe back from ``shoe`` for the next round.
public struct Round: Sendable {
    public enum Action: String, Codable, CaseIterable, Hashable, Sendable {
        case hit, stand, double, split, surrender
    }

    public enum Phase: Hashable, Sendable {
        /// The dealer shows an ace and offers insurance (and even money on a blackjack).
        case insurance
        /// The player acts on this hand.
        case player(spot: Int, hand: Int)
        /// The dealer has played and every hand is settled.
        case finished
    }

    public enum Outcome: String, Codable, Hashable, Sendable {
        case blackjack, win, push, loss, bust, surrender
    }

    public enum Error: Swift.Error, Hashable, Sendable {
        case notAllowed(Action)
        case notOfferingInsurance
        case noSuchSpot(Int)
        case shoe(Shoe.Error)
    }

    /// One of a spot's hands. A spot has several after splits.
    public struct PlayerHand: Hashable, Sendable {
        public internal(set) var hand: Hand
        /// The bet placed on this hand before any double.
        public let bet: Double
        /// No more actions on this hand: stood, doubled, surrendered, busted, reached 21 or split aces.
        public internal(set) var isFinished = false
        public internal(set) var outcome: Outcome?
        /// Money won (positive) or lost (negative) on this hand, once settled.
        public internal(set) var net: Double?

        /// Money at risk on the hand: the bet, doubled if the hand was doubled.
        public var wager: Double { hand.isDoubled ? 2 * bet : bet }
    }

    /// A betting spot and the hands played on it.
    public struct Spot: Hashable, Sendable {
        public let bet: Double
        public internal(set) var hands: [PlayerHand]
        /// The insurance bet, zero when declined.
        public internal(set) var insurance: Double = 0
        public internal(set) var insuranceNet: Double?

        /// Everything the spot won or lost in the round, once settled.
        public var net: Double { hands.reduce(insuranceNet ?? 0) { $0 + ($1.net ?? 0) } }
    }

    public let rules: RuleSet
    public private(set) var shoe: Shoe
    public private(set) var spots: [Spot]
    public private(set) var dealer = Hand()
    public private(set) var phase: Phase = .finished
    /// Cards in the order a player at the table sees them. The hole card appears when it is turned over.
    public private(set) var revealedCards: [Card] = []

    /// Deals a new round.
    /// - Parameter bets: one positive bet per spot, left to right.
    public init(rules: RuleSet, shoe: Shoe, bets: [Double]) throws(Error) {
        precondition(!bets.isEmpty && bets.allSatisfy { $0 > 0 }, "A round needs at least one positive bet")
        self.rules = rules
        self.shoe = shoe
        self.spots = bets.map { Spot(bet: $0, hands: [PlayerHand(hand: Hand(), bet: $0)]) }

        for index in spots.indices {
            spots[index].hands[0].hand.add(try draw())
        }
        dealer.add(try draw())
        for index in spots.indices {
            spots[index].hands[0].hand.add(try draw())
        }
        if rules.holeCard == .peek {
            dealer.add(try draw(revealed: false))
        }

        if rules.holeCard == .peek && dealer.cards[0].rank == .ace {
            phase = .insurance
        } else {
            try peekAndStart()
        }
    }

    /// The dealer's face-up card.
    public var dealerUpCard: Card { dealer.cards[0] }

    /// What the player may do on the current hand.
    public var allowedActions: Set<Action> {
        guard case .player(let spotIndex, let handIndex) = phase else { return [] }
        let spot = spots[spotIndex]
        let hand = spot.hands[handIndex].hand
        let canSplit =
            hand.isPair && spot.hands.count < rules.maxHands
            && (hand.pairRank != .ace || !hand.isFromSplit || rules.resplitAces)
        if hand.isSplitAces && !rules.hitSplitAces {
            return canSplit ? [.stand, .split] : [.stand]
        }
        var actions: Set<Action> = [.stand]
        if hand.total < 21 { actions.insert(.hit) }
        if rules.allowsDouble(on: hand) { actions.insert(.double) }
        if canSplit { actions.insert(.split) }
        if rules.surrender == .late && spot.hands.count == 1 && hand.cards.count == 2 && !hand.isFromSplit {
            actions.insert(.surrender)
        }
        return actions
    }

    /// Answers the insurance offer: the spots in `spots` buy insurance for half their bet. A spot with a blackjack
    /// that buys insurance is taking even money.
    public mutating func resolveInsurance(taking spots: Set<Int> = []) throws(Error) {
        guard phase == .insurance else { throw .notOfferingInsurance }
        for index in spots {
            guard self.spots.indices.contains(index) else { throw .noSuchSpot(index) }
            self.spots[index].insurance = self.spots[index].bet / 2
        }
        try peekAndStart()
    }

    /// Plays `action` on the current hand.
    public mutating func perform(_ action: Action) throws(Error) {
        guard case .player(let spotIndex, let handIndex) = phase, allowedActions.contains(action) else {
            throw .notAllowed(action)
        }
        switch action {
        case .hit:
            spots[spotIndex].hands[handIndex].hand.add(try draw())
            let hand = spots[spotIndex].hands[handIndex].hand
            if hand.isBusted || hand.total == 21 { spots[spotIndex].hands[handIndex].isFinished = true }
        case .stand:
            spots[spotIndex].hands[handIndex].isFinished = true
        case .double:
            spots[spotIndex].hands[handIndex].hand.double(with: try draw())
            spots[spotIndex].hands[handIndex].isFinished = true
        case .split:
            let bet = spots[spotIndex].hands[handIndex].bet
            let (first, second) = spots[spotIndex].hands[handIndex].hand.split()
            spots[spotIndex].hands[handIndex] = PlayerHand(hand: first, bet: bet)
            spots[spotIndex].hands.insert(PlayerHand(hand: second, bet: bet), at: handIndex + 1)
        case .surrender:
            spots[spotIndex].hands[handIndex].hand.surrender()
            spots[spotIndex].hands[handIndex].isFinished = true
        }
        try advance()
    }

    // MARK: - Flow

    private mutating func draw(revealed: Bool = true) throws(Error) -> Card {
        let card: Card
        do {
            card = try shoe.deal()
        } catch {
            throw .shoe(error)
        }
        if revealed { revealedCards.append(card) }
        return card
    }

    /// In a hole-card game the dealer checks for blackjack with an ace or ten up; a dealer blackjack ends the round.
    private mutating func peekAndStart() throws(Error) {
        let up = dealerUpCard.rank
        if rules.holeCard == .peek && (up == .ace || up.isTenValued) && dealer.isBlackjack {
            revealHoleCard()
            settle()
            return
        }
        for spotIndex in spots.indices where spots[spotIndex].hands[0].hand.isBlackjack {
            spots[spotIndex].hands[0].isFinished = true
        }
        try advance()
    }

    /// Moves to the next hand that still needs the player, dealing the second card of a split hand first.
    private mutating func advance() throws(Error) {
        for spotIndex in spots.indices {
            var handIndex = 0
            while handIndex < spots[spotIndex].hands.count {
                if !spots[spotIndex].hands[handIndex].isFinished {
                    try prepareHand(spot: spotIndex, hand: handIndex)
                    if !spots[spotIndex].hands[handIndex].isFinished {
                        phase = .player(spot: spotIndex, hand: handIndex)
                        return
                    }
                }
                handIndex += 1
            }
        }
        try playDealer()
    }

    /// A hand from a split gets its second card when play reaches it. Split aces then stand unless the rules let
    /// them be hit or resplit; a hand of 21 needs nothing more.
    private mutating func prepareHand(spot spotIndex: Int, hand handIndex: Int) throws(Error) {
        if spots[spotIndex].hands[handIndex].hand.cards.count == 1 {
            spots[spotIndex].hands[handIndex].hand.add(try draw())
        }
        let hand = spots[spotIndex].hands[handIndex].hand
        let canResplitAces =
            hand.pairRank == .ace && rules.resplitAces && spots[spotIndex].hands.count < rules.maxHands
        if hand.total == 21 || (hand.isSplitAces && !rules.hitSplitAces && !canResplitAces) {
            spots[spotIndex].hands[handIndex].isFinished = true
        }
    }

    private mutating func revealHoleCard() {
        if rules.holeCard == .peek, dealer.cards.count >= 2 {
            revealedCards.append(dealer.cards[1])
        }
    }

    private mutating func playDealer() throws(Error) {
        let hands = spots.flatMap(\.hands).map(\.hand)
        let live = hands.contains { !$0.isBusted && !$0.isSurrendered && !$0.isBlackjack }
        let blackjacks = hands.contains(where: \.isBlackjack)
        switch rules.holeCard {
        case .peek:
            revealHoleCard()
        case .none:
            if live || blackjacks { dealer.add(try draw()) }
        }
        if live && !dealer.isBlackjack {
            while dealerHits {
                dealer.add(try draw())
            }
        }
        settle()
    }

    private var dealerHits: Bool {
        dealer.total < 17 || (dealer.total == 17 && dealer.isSoft && rules.dealerHitsSoft17)
    }

    // MARK: - Settlement

    private mutating func settle() {
        let ratio = rules.blackjackPayout.ratio
        for spotIndex in spots.indices {
            for handIndex in spots[spotIndex].hands.indices {
                let playerHand = spots[spotIndex].hands[handIndex]
                let (outcome, net) = Self.result(of: playerHand, against: dealer, blackjackRatio: ratio)
                spots[spotIndex].hands[handIndex].outcome = outcome
                spots[spotIndex].hands[handIndex].net = net
                spots[spotIndex].hands[handIndex].isFinished = true
            }
            let insurance = spots[spotIndex].insurance
            if insurance > 0 {
                spots[spotIndex].insuranceNet = dealer.isBlackjack ? 2 * insurance : -insurance
            }
        }
        phase = .finished
        shoe.endRound()
    }

    private static func result(
        of playerHand: PlayerHand,
        against dealer: Hand,
        blackjackRatio ratio: (numerator: Int, denominator: Int)
    ) -> (Outcome, Double) {
        let hand = playerHand.hand
        let wager = playerHand.wager
        if hand.isSurrendered { return (.surrender, -wager / 2) }
        if hand.isBusted { return (.bust, -wager) }
        if hand.isBlackjack {
            if dealer.isBlackjack { return (.push, 0) }
            return (.blackjack, wager * Double(ratio.numerator) / Double(ratio.denominator))
        }
        if dealer.isBlackjack || (!dealer.isBusted && dealer.total > hand.total) { return (.loss, -wager) }
        if dealer.isBusted || hand.total > dealer.total { return (.win, wager) }
        return (.push, 0)
    }
}
