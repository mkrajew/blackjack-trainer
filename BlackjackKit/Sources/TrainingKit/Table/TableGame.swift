import BlackjackCore

/// Rounds at a casino table, card by card, for the table drills (D22): virtual players on basic strategy and
/// optionally the user's spot.
///
/// Every round is a BlackjackCore ``Round`` dealt from a real ``Shoe``; the game only decides what the virtual
/// players do (basic strategy, never insurance) and cuts the round into ``TableSnapshot`` frames, one per card a
/// player at the table would see appear. ``counter`` counts the cards as their frames are taken, so it always holds
/// the count of what is on screen. When the user is to act, ``step()`` returns ``Step/userInsurance`` or
/// ``Step/userPlay(_:)`` and the caller answers with ``resolveInsurance(userTakes:)`` or ``perform(_:)``.
public struct TableGame: Sendable {
    /// A frame to show and the cards that became visible in it, in the order they appeared.
    public struct Frame: Hashable, Sendable {
        public var snapshot: TableSnapshot
        public var cards: [Card]
    }

    /// The user's hand to play.
    public struct UserTurn: Hashable, Sendable {
        public var hand: Hand
        public var dealerUpCard: Card
        public var handsOnSpot: Int
        public var allowed: Set<PlayerAction>
    }

    public enum Step: Hashable, Sendable {
        case frame(Frame)
        /// The dealer shows an ace: the user decides on insurance.
        case userInsurance
        case userPlay(UserTurn)
        /// The round is over and its last frame was shown, or no round has started.
        case roundOver
    }

    public let rules: RuleSet
    public let advisor: StrategyAdvisor
    public private(set) var shoe: Shoe
    /// The count of every card shown since the shuffle.
    public private(set) var counter: Counter
    public private(set) var round: Round?
    /// Rounds started, from 1.
    public private(set) var roundNumber = 0
    /// The user's spot in the current round, if the user plays.
    public private(set) var userSpot: Int?
    private var pending: [Frame] = []

    public init(
        rules: RuleSet,
        system: CountingSystem,
        advisor: StrategyAdvisor,
        generator: some RandomNumberGenerator & Sendable
    ) {
        self.rules = rules
        self.advisor = advisor
        self.shoe = Shoe(
            decks: rules.decks, mode: .cutCard(penetration: rules.penetration), generator: generator)
        self.counter = Counter(system: system, decks: rules.decks)
    }

    /// A table that goes on with a shoe already in use and its count.
    public init(rules: RuleSet, shoe: Shoe, counter: Counter, advisor: StrategyAdvisor) {
        self.rules = rules
        self.advisor = advisor
        self.shoe = shoe
        self.counter = counter
    }

    // MARK: - Shoe

    /// Cards still in the shoe, the round's cards already out.
    public var cardsRemaining: Int { (round?.shoe ?? shoe).cardsRemaining }

    public var tray: TrayState { TrayState(decks: rules.decks, cardsRemaining: cardsRemaining) }

    /// The floored true count of the cards shown so far (D10, D16).
    public var trueCount: Int {
        TrueCount.value(runningCount: counter.runningCount, cardsRemaining: cardsRemaining)
    }

    /// Deals `cards` into the discard tray unseen and counts them: the shoe as the user finds it when sitting down.
    public mutating func burn(_ cards: Int) {
        let count = min(cards, max((shoe.cutCardPosition ?? shoe.totalCards) - shoe.cardsDealt - 1, 0))
        let burned = (0..<count).compactMap { _ in try? shoe.deal() }
        shoe.endRound()
        counter.count(burned)
    }

    /// Shuffles if the cut card came out in the last round; returns whether it did. The count starts again.
    public mutating func shuffleIfNeeded() -> Bool {
        guard shoe.needsShuffle else { return false }
        shoe.shuffle()
        counter.reset()
        return true
    }

    /// A table without cards, with a notice.
    public func emptySnapshot(seats: Int, userSpot: Int?, notice: TableSnapshot.Notice?) -> TableSnapshot {
        TableSnapshot(
            seats: (0..<seats).map { TableSnapshot.Seat(hands: [], bet: 0, isUser: $0 == userSpot) },
            round: roundNumber,
            tray: tray,
            notice: notice
        )
    }

    // MARK: - Round

    /// Deals a new round to `spots` spots; the user, if playing, sits at `userSpot` with `userBet` units and every
    /// other spot bets one unit. The shoe must have been shuffled if needed.
    public mutating func startRound(spots: Int, userSpot: Int?, userBet: Int) {
        precondition(spots > 0 && userBet > 0, "A round needs a spot and a positive bet")
        precondition(userSpot.map { (0..<spots).contains($0) } ?? true, "The user's spot must be at the table")
        roundNumber += 1
        self.userSpot = userSpot
        let bets = (0..<spots).map { Double($0 == userSpot ? userBet : 1) }
        do {
            let round = try Round(rules: rules, shoe: shoe, bets: bets)
            self.round = round
            queueInitialDeal(of: round)
        } catch {
            // The cut card always comes out long before the shoe runs dry; a dry shoe is shuffled and dealt again.
            shoe.shuffle()
            counter.reset()
            self.round = try? Round(rules: rules, shoe: shoe, bets: bets)
            if let round { queueInitialDeal(of: round) }
        }
    }

    /// The next thing to show or ask. Virtual players act here.
    public mutating func step() -> Step {
        if !pending.isEmpty {
            let frame = pending.removeFirst()
            counter.count(frame.cards)
            return .frame(frame)
        }
        guard let round else { return .roundOver }
        switch round.phase {
        case .insurance:
            if userSpot != nil { return .userInsurance }
            apply { try $0.resolveInsurance() }
            return step()
        case .player(let spot, let hand):
            let hands = round.spots[spot].hands
            if spot == userSpot {
                return .userPlay(
                    UserTurn(
                        hand: hands[hand].hand,
                        dealerUpCard: round.dealerUpCard,
                        handsOnSpot: hands.count,
                        allowed: round.allowedActions
                    ))
            }
            let action = advisor.action(
                for: hands[hand].hand, dealerUpCard: round.dealerUpCard.rank, handsOnSpot: hands.count)
            apply { try $0.perform(action) }
            return step()
        case .finished:
            shoe = round.shoe
            self.round = nil
            return .roundOver
        }
    }

    /// The user's insurance answer; virtual players decline.
    public mutating func resolveInsurance(userTakes: Bool) {
        let taking: Set<Int> = userTakes ? Set([userSpot].compactMap { $0 }) : []
        apply { try $0.resolveInsurance(taking: taking) }
    }

    /// The user's play on the current hand. An action the rules do not allow right now is replaced by `fallback`.
    public mutating func perform(_ action: PlayerAction, fallback: PlayerAction) {
        let allowed = round?.allowedActions ?? []
        let chosen = allowed.contains(action) ? action : fallback
        apply { try $0.perform(chosen) }
    }

    /// The snapshot of the current round as it stands, for a question.
    public var snapshot: TableSnapshot {
        guard let round else { return emptySnapshot(seats: 0, userSpot: nil, notice: nil) }
        return snapshot(of: round, dealerCards: round.phase == .finished ? round.dealer.cards.count : 1)
    }

    // MARK: - Frames

    private mutating func apply(_ change: (inout Round) throws -> Void) {
        guard var round else { return }
        let before = round.revealedCards.count
        let handsBefore = round.spots.map(\.hands.count)
        var actingHand: (spot: Int, hand: Int)?
        var cardCountsBefore: [Int] = []
        var wasDoubled = false
        if case .player(let spot, let hand) = round.phase {
            actingHand = (spot, hand)
            cardCountsBefore = round.spots[spot].hands.map { $0.hand.cards.count }
            wasDoubled = round.spots[spot].hands[hand].hand.isDoubled
        }
        do {
            try change(&round)
        } catch {
            preconditionFailure("The table played a move the round refused: \(error)")
        }
        self.round = round
        let new = Array(round.revealedCards[before...])
        // The hands of the acting spot that got a card, one entry per card in the order they were dealt. After a split
        // the pair is parted first: each of its two hands then holds one card.
        var deals = CardDeals(spot: actingHand?.spot ?? 0, hands: [], isSplit: false, doubledHand: nil)
        if let acting = actingHand {
            let hands = round.spots[acting.spot].hands
            deals.isSplit = hands.count > handsBefore[acting.spot]
            if !wasDoubled && hands[acting.hand].hand.isDoubled { deals.doubledHand = acting.hand }
            var held = cardCountsBefore
            if deals.isSplit { held.replaceSubrange(acting.hand...acting.hand, with: [1, 1]) }
            for index in acting.hand..<hands.count where index < held.count {
                deals.hands += Array(repeating: index, count: max(hands[index].hand.cards.count - held[index], 0))
            }
        }
        guard round.phase == .finished else {
            pending += playerFrames(of: round, cards: new, deals: deals, dealerCards: 1, settled: false)
            return
        }
        // The dealer's cards after the up card come last: the hole card, then the dealer's hits.
        let dealerReveals = max(round.dealer.cards.count - 1, 0)
        let playerCards = Array(new.dropLast(min(dealerReveals, new.count)))
        let dealerCards = Array(new.suffix(min(dealerReveals, new.count)))
        if dealerCards.isEmpty {
            pending += playerFrames(
                of: round, cards: playerCards, deals: deals, dealerCards: round.dealer.cards.count, settled: true)
            return
        }
        pending += playerFrames(of: round, cards: playerCards, deals: deals, dealerCards: 1, settled: false)
        let shownBefore = round.dealer.cards.count - dealerCards.count
        for (offset, card) in dealerCards.enumerated() {
            let shown = shownBefore + offset + 1
            let last = offset == dealerCards.count - 1
            pending.append(
                Frame(snapshot: snapshot(of: round, dealerCards: shown, settled: last, newCards: 1), cards: [card]))
        }
    }

    /// Which hand each card of one move went to.
    private struct CardDeals {
        var spot: Int
        /// The hand index of each card, in dealing order.
        var hands: [Int]
        var isSplit: Bool
        /// The hand that was doubled by this move: its extra bet goes down before its card.
        var doubledHand: Int?
    }

    /// The frames for the player's cards of one move: one frame per card, each added to its hand in turn, so cards
    /// never arrive together. After a split a frame with the pair parted (one card per hand) comes first.
    private func playerFrames(
        of round: Round, cards: [Card], deals: CardDeals, dealerCards: Int, settled: Bool
    ) -> [Frame] {
        let final = snapshot(of: round, dealerCards: dealerCards, settled: settled, newCards: cards.count)
        guard deals.isSplit || deals.doubledHand != nil || cards.count > 1, deals.hands.count == cards.count else {
            return [Frame(snapshot: final, cards: cards)]
        }
        // Take the cards off the hands they were dealt to, last first, to see the table before them.
        var shown = final
        shown.isSettled = false
        shown.newCards = 0
        for index in deals.hands.reversed() {
            var hand = shown.seats[deals.spot].hands[index]
            hand.outcome = nil
            hand.net = nil
            hand.hand = Hand(Array(hand.hand.cards.dropLast()), isFromSplit: hand.hand.isFromSplit)
            shown.seats[deals.spot].hands[index] = hand
        }
        var frames: [Frame] = []
        if deals.isSplit || deals.doubledHand != nil {
            // The pair parted, or the second bet of a double on the table, before any card arrives.
            var first = shown
            if let doubled = deals.doubledHand { first.seats[deals.spot].hands[doubled].isDoubleBetPlaced = true }
            frames.append(Frame(snapshot: first, cards: []))
        }
        for (offset, index) in deals.hands.enumerated() {
            shown.seats[deals.spot].hands[index].hand = final.seats[deals.spot].hands[index].hand
            var frame = shown
            frame.newCards = 1
            if offset == cards.count - 1 {
                frame = final
                frame.newCards = 1
            }
            frames.append(Frame(snapshot: frame, cards: [cards[offset]]))
        }
        return frames
    }

    /// One frame per card of the first deal: a card to each spot, the dealer's up card, a second card to each
    /// spot, then the hole card face down. If the round already ended (a dealer blackjack), the reveal follows.
    private mutating func queueInitialDeal(of round: Round) {
        let spots = round.spots.count
        let first = round.spots.map { $0.hands[0].hand.cards[0] }
        let second = round.spots.map { $0.hands[0].hand.cards[1] }
        let upCard = round.dealer.cards[0]
        let order = first + [upCard] + second
        for index in order.indices {
            var snapshot = snapshot(of: round, dealerCards: index >= spots ? 1 : 0, newCards: 1)
            snapshot.showsHoleCard = false
            for spot in 0..<spots {
                var cards: [Card] = []
                if index >= spot { cards.append(first[spot]) }
                if index >= spots + 1 + spot { cards.append(second[spot]) }
                snapshot.seats[spot].hands = [TableSnapshot.SeatHand(hand: Hand(cards))]
            }
            pending.append(Frame(snapshot: snapshot, cards: [order[index]]))
        }
        if rules.holeCard == .peek, var last = pending.last {
            last.snapshot.showsHoleCard = true
            pending[pending.count - 1] = last
        }
        if round.phase == .finished {
            // A dealer blackjack on the peek: the hole card is turned over and the round settles at once.
            let dealerCards = Array(round.revealedCards.dropFirst(order.count))
            for (offset, card) in dealerCards.enumerated() {
                pending.append(
                    Frame(
                        snapshot: snapshot(
                            of: round, dealerCards: 1 + offset + 1, settled: offset == dealerCards.count - 1,
                            newCards: 1),
                        cards: [card]))
            }
        } else if case .player(let spot, let hand) = round.phase, var last = pending.last {
            // Mark the first hand to act on the last deal frame.
            last.snapshot = snapshot(of: round, dealerCards: 1, newCards: 1)
            last.snapshot.seats[spot].hands[hand].isActive = true
            pending[pending.count - 1] = last
        }
    }

    /// The round with the dealer's first `dealerCards` cards face up; hands are settled only when `settled`.
    private func snapshot(
        of round: Round, dealerCards: Int, settled: Bool = false, newCards: Int = 0
    ) -> TableSnapshot {
        var active: (Int, Int)?
        if case .player(let spot, let hand) = round.phase { active = (spot, hand) }
        let seats = round.spots.enumerated().map { spotIndex, spot in
            TableSnapshot.Seat(
                hands: spot.hands.enumerated().map { handIndex, playerHand in
                    TableSnapshot.SeatHand(
                        hand: playerHand.hand,
                        isActive: active.map { $0 == (spotIndex, handIndex) } ?? false,
                        outcome: settled ? playerHand.outcome : nil,
                        net: settled ? playerHand.net : nil
                    )
                },
                bet: Int(spot.bet),
                isUser: spotIndex == userSpot,
                tookInsurance: spot.insurance > 0,
                insuranceBet: spot.insurance,
                insuranceNet: settled ? spot.insuranceNet : nil
            )
        }
        let shown = min(dealerCards, round.dealer.cards.count)
        return TableSnapshot(
            seats: seats,
            dealer: Array(round.dealer.cards.prefix(shown)),
            showsHoleCard: rules.holeCard == .peek && shown == 1 && round.dealer.cards.count >= 2,
            isSettled: settled,
            round: roundNumber,
            tray: TrayState(decks: rules.decks, cardsRemaining: round.shoe.cardsRemaining),
            newCards: newCards
        )
    }
}
