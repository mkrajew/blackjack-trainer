import BlackjackCore

/// What a player at the table sees at one moment: every spot's hands, the dealer's cards and the discard tray.
///
/// The presenter draws it as it is; it never works out cards, totals or results itself (D4). Snapshots are values,
/// so a stored one shows exactly the same table again (a replayed mistake, D22 C2).
public struct TableSnapshot: Hashable, Sendable {
    /// A hand on a spot.
    public struct SeatHand: Hashable, Sendable {
        public var hand: Hand
        /// The hand the player is acting on.
        public var isActive: Bool
        /// Once settled.
        public var outcome: Round.Outcome?
        /// Units won (positive) or lost (negative), once settled.
        public var net: Double?
        /// The second bet of a double is on the table but its card has not come yet, so a presenter can show the chips
        /// going down first. Once the card is dealt, `hand.isDoubled` says the same.
        public var isDoubleBetPlaced: Bool

        public init(
            hand: Hand, isActive: Bool = false, outcome: Round.Outcome? = nil, net: Double? = nil,
            isDoubleBetPlaced: Bool = false
        ) {
            self.hand = hand
            self.isActive = isActive
            self.outcome = outcome
            self.net = net
            self.isDoubleBetPlaced = isDoubleBetPlaced
        }
    }

    /// A betting spot, left to right as the dealer deals.
    public struct Seat: Hashable, Sendable {
        public var hands: [SeatHand]
        /// The bet in units.
        public var bet: Int
        public var isUser: Bool
        public var tookInsurance: Bool
        /// The insurance bet in units, 0 when declined (half the bet).
        public var insuranceBet: Double
        /// Units the insurance won (2 to 1) or lost, once settled.
        public var insuranceNet: Double?

        public init(
            hands: [SeatHand], bet: Int, isUser: Bool = false, tookInsurance: Bool = false, insuranceBet: Double = 0,
            insuranceNet: Double? = nil
        ) {
            self.hands = hands
            self.bet = bet
            self.isUser = isUser
            self.tookInsurance = tookInsurance
            self.insuranceBet = insuranceBet
            self.insuranceNet = insuranceNet
        }

        /// Everything the spot won or lost, once settled.
        public var net: Double? {
            let nets = hands.compactMap(\.net)
            return nets.count == hands.count && !hands.isEmpty ? nets.reduce(0, +) : nil
        }
    }

    /// A message over the table.
    public enum Notice: Hashable, Sendable {
        /// The user sat down mid-shoe; the count so far.
        case joined(runningCount: Double)
        /// The shoe was shuffled; the count starts again here.
        case shuffled(startingCount: Double)
    }

    public var seats: [Seat]
    /// The dealer's face-up cards, the up card first.
    public var dealer: [Card]
    /// The hole card lies face down next to the up card.
    public var showsHoleCard: Bool
    /// The round is over and every hand is settled.
    public var isSettled: Bool
    /// The round in the session, from 1; 0 before the first.
    public var round: Int
    /// The shoe, for the discard tray.
    public var tray: TrayState
    public var notice: Notice?
    /// Cards that became visible in this snapshot.
    public var newCards: Int

    public init(
        seats: [Seat] = [],
        dealer: [Card] = [],
        showsHoleCard: Bool = false,
        isSettled: Bool = false,
        round: Int = 0,
        tray: TrayState,
        notice: Notice? = nil,
        newCards: Int = 0
    ) {
        self.seats = seats
        self.dealer = dealer
        self.showsHoleCard = showsHoleCard
        self.isSettled = isSettled
        self.round = round
        self.tray = tray
        self.notice = notice
        self.newCards = newCards
    }

    /// The dealer's visible cards as a hand, for the total.
    public var dealerHand: Hand { Hand(dealer) }

    /// The user's spot, if the user sits at the table.
    public var userSeat: Seat? { seats.first(where: \.isUser) }
}
