/// The rules of a blackjack table. Strategy charts, deviations, rounds and drills all read the same rule set.
public struct RuleSet: Hashable, Sendable {
    /// Which two-card totals the player may double on.
    public enum DoubleRule: String, Codable, Hashable, Sendable {
        case anyTwoCards = "any"
        case nineToEleven = "9-11"
        case tenAndEleven = "10-11"
    }

    public enum Surrender: String, Codable, Hashable, Sendable {
        case none
        /// After the dealer has checked for blackjack, on the first two cards only.
        case late
    }

    /// Whether the dealer takes a hole card and checks it for blackjack.
    public enum HoleCard: String, Codable, Hashable, Sendable {
        /// American style: hole card, and with an ace or ten up the dealer peeks before the player acts.
        case peek
        /// European style (ENHC): no hole card until the player has acted.
        case none
    }

    public enum BlackjackPayout: String, Codable, Hashable, Sendable {
        case threeToTwo = "3:2"
        case sixToFive = "6:5"

        /// Winnings per unit bet on a blackjack.
        public var ratio: (numerator: Int, denominator: Int) {
            switch self {
            case .threeToTwo: (3, 2)
            case .sixToFive: (6, 5)
            }
        }
    }

    public enum ValidationError: Error, Hashable, Sendable {
        case decks(Int)
        case maxHands(Int)
        case penetration(Double)
    }

    public var decks: Int
    public var dealerHitsSoft17: Bool
    public var doubleAfterSplit: Bool
    public var doubleRule: DoubleRule
    public var surrender: Surrender
    public var blackjackPayout: BlackjackPayout
    /// Most hands a player may hold after splitting (4 means up to three splits).
    public var maxHands: Int
    public var resplitAces: Bool
    /// A split ace may take more than its one card.
    public var hitSplitAces: Bool
    public var holeCard: HoleCard
    /// Share of the shoe dealt before the cut card, 0–1.
    public var penetration: Double

    public init(
        decks: Int,
        dealerHitsSoft17: Bool,
        doubleAfterSplit: Bool,
        doubleRule: DoubleRule = .anyTwoCards,
        surrender: Surrender,
        blackjackPayout: BlackjackPayout = .threeToTwo,
        maxHands: Int = 4,
        resplitAces: Bool = false,
        hitSplitAces: Bool = false,
        holeCard: HoleCard = .peek,
        penetration: Double = 0.75
    ) {
        self.decks = decks
        self.dealerHitsSoft17 = dealerHitsSoft17
        self.doubleAfterSplit = doubleAfterSplit
        self.doubleRule = doubleRule
        self.surrender = surrender
        self.blackjackPayout = blackjackPayout
        self.maxHands = maxHands
        self.resplitAces = resplitAces
        self.hitSplitAces = hitSplitAces
        self.holeCard = holeCard
        self.penetration = penetration
    }

    /// The app's default table (D9): 6 decks, dealer stands on soft 17, double after split, late surrender,
    /// blackjack pays 3:2, about 75 % penetration, hole card with peek. Split to four hands, no resplitting or hitting
    /// split aces, as in the reference chart's calculator settings.
    public static let standard = RuleSet(
        decks: 6,
        dealerHitsSoft17: false,
        doubleAfterSplit: true,
        surrender: .late
    )

    /// Names the rules that change basic strategy, e.g. `6D-S17-DAS-LS`. Strategy charts, deviations and test
    /// vectors refer to rules by this key. Payout, penetration, split limits and doubling restrictions are left out:
    /// they do not change which play a chart cell holds (doubling restrictions are handled by compound actions).
    public var strategyKey: String {
        var parts = ["\(decks)D", dealerHitsSoft17 ? "H17" : "S17"]
        if doubleAfterSplit { parts.append("DAS") }
        if surrender == .late { parts.append("LS") }
        if holeCard == .none { parts.append("ENHC") }
        return parts.joined(separator: "-")
    }

    /// Whether the player may double a two-card hand with this hard or soft total, ignoring the split rule.
    public func allowsDouble(on hand: Hand) -> Bool {
        guard hand.cards.count == 2 else { return false }
        if hand.isFromSplit && !doubleAfterSplit { return false }
        switch doubleRule {
        case .anyTwoCards: return true
        case .nineToEleven: return !hand.isSoft && (9...11).contains(hand.total)
        case .tenAndEleven: return !hand.isSoft && (10...11).contains(hand.total)
        }
    }

    /// Whether the dealer must draw to this hand: below 17, and on soft 17 when the dealer hits soft 17.
    public func dealerHits(_ hand: Hand) -> Bool {
        hand.total < 17 || (hand.total == 17 && hand.isSoft && dealerHitsSoft17)
    }

    /// Throws when a value is outside what the engine supports.
    public func validate() throws(ValidationError) {
        guard (1...8).contains(decks) else { throw .decks(decks) }
        guard (1...4).contains(maxHands) else { throw .maxHands(maxHands) }
        guard penetration > 0 && penetration <= 1 else { throw .penetration(penetration) }
    }
}

extension RuleSet: Codable {
    private enum CodingKeys: String, CodingKey {
        case decks, dealerHitsSoft17, doubleAfterSplit, doubleRule, surrender, blackjackPayout, maxHands, resplitAces
        case hitSplitAces, holeCard, penetration
    }

    /// Decodes a rule set; missing optional rules take the defaults of ``standard`` and the result is validated.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = RuleSet.standard
        self.init(
            decks: try container.decode(Int.self, forKey: .decks),
            dealerHitsSoft17: try container.decode(Bool.self, forKey: .dealerHitsSoft17),
            doubleAfterSplit: try container.decode(Bool.self, forKey: .doubleAfterSplit),
            doubleRule: try container.decodeIfPresent(DoubleRule.self, forKey: .doubleRule) ?? defaults.doubleRule,
            surrender: try container.decode(Surrender.self, forKey: .surrender),
            blackjackPayout: try container.decodeIfPresent(BlackjackPayout.self, forKey: .blackjackPayout)
                ?? defaults.blackjackPayout,
            maxHands: try container.decodeIfPresent(Int.self, forKey: .maxHands) ?? defaults.maxHands,
            resplitAces: try container.decodeIfPresent(Bool.self, forKey: .resplitAces) ?? defaults.resplitAces,
            hitSplitAces: try container.decodeIfPresent(Bool.self, forKey: .hitSplitAces) ?? defaults.hitSplitAces,
            holeCard: try container.decodeIfPresent(HoleCard.self, forKey: .holeCard) ?? defaults.holeCard,
            penetration: try container.decodeIfPresent(Double.self, forKey: .penetration) ?? defaults.penetration
        )
        do {
            try validate()
        } catch {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid rule set: \(error)")
            )
        }
    }
}
