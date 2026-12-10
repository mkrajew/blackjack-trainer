/// Gives the play for a concrete situation: the hand, the dealer's up card, what the rules allow right now and,
/// optionally, the true count.
///
/// Without a true count the advice is basic strategy. With one, the advisor applies the deviations (D16): a surrender
/// departure first (where late surrender is allowed), then a playing departure, then basic strategy.
public struct StrategyAdvisor: Hashable, Sendable {
    /// The play and where it comes from, for feedback such as "Basic strategy says hit, but at TC ≥ 0 you stand".
    public struct Advice: Hashable, Sendable {
        public var action: PlayerAction
        /// The chart cell for this hand.
        public var row: StrategyChart.Row
        public var code: StrategyChart.Code
        /// The basic strategy play, ignoring the count.
        public var basicAction: PlayerAction
        /// The playing departure that decided the play, if any.
        public var play: DeviationSet.Play?
        /// The surrender departure that decided the play, if any.
        public var surrender: DeviationSet.Surrender?

        /// The count changed the play away from basic strategy.
        public var isDeviation: Bool { action != basicAction }
    }

    public let rules: RuleSet
    public let chart: StrategyChart
    public let deviations: DeviationSet?

    public init(rules: RuleSet, chart: StrategyChart, deviations: DeviationSet? = nil) {
        self.rules = rules
        self.chart = chart
        self.deviations = deviations
    }

    /// An advisor with the shipped chart for these rules and, if there are any, the shipped deviations for the
    /// counting system.
    public init(rules: RuleSet = .standard, countingSystem: String? = "hi-lo") throws {
        let deviations = try countingSystem.flatMap { id in
            try DeviationSet.builtIn().first { $0.countingSystem == id && $0.rules.contains(rules.strategyKey) }
        }
        self.init(rules: rules, chart: try StrategyChart.builtIn(for: rules), deviations: deviations)
    }

    /// The play.
    /// - Parameters:
    ///   - handsOnSpot: hands the player holds on this spot (more than one after a split).
    ///   - trueCount: the floored true count (``TrueCount``), or `nil` for basic strategy.
    public func action(
        for hand: Hand, dealerUpCard: Rank, handsOnSpot: Int = 1, trueCount: Int? = nil
    ) -> PlayerAction {
        advice(for: hand, dealerUpCard: dealerUpCard, handsOnSpot: handsOnSpot, trueCount: trueCount).action
    }

    /// Whether to take insurance (or even money): never in basic strategy, at or above the insurance index with
    /// deviations.
    public func takesInsurance(trueCount: Int?) -> Bool {
        guard let trueCount, let deviations else { return false }
        return trueCount >= deviations.insuranceIndex
    }

    /// The play with the chart cell and any departure it comes from.
    ///
    /// A pair that may be split is read from the pair row; any other hand, including a pair that cannot be split
    /// any more, from its hard or soft total. Compound codes fall back as the chart's legend says when doubling,
    /// splitting or surrender is not allowed. A hand that may only stand (split aces) stands.
    public func advice(
        for hand: Hand, dealerUpCard: Rank, handsOnSpot: Int = 1, trueCount: Int? = nil
    ) -> Advice {
        precondition(hand.cards.count >= 2 && !hand.isBusted, "Advice needs a live hand of two or more cards")
        let allowed = rules.allowedActions(for: hand, handsOnSpot: handsOnSpot)
        let totalRow: StrategyChart.Row = hand.isSoft ? .soft(hand.total) : .hard(hand.total)
        var row = totalRow
        if let pairRank = hand.pairRank, allowed.contains(.split) {
            row = .pair(pairRank)
        }
        let code = chart.code(row, dealer: dealerUpCard)
        let basic = legal(resolve(code, allowed: allowed), allowed: allowed)
        var advice = Advice(action: basic, row: row, code: code, basicAction: basic)
        guard let trueCount, let deviations else { return advice }

        // A pair that basic strategy splits keeps its pair row; any other hand is also looked up by its total
        // (a pair of fives plays as a 10).
        let splits = basic == .split

        // Surrender first: a surrender departure decides whether to give up the hand; without one, basic
        // strategy's surrender stands.
        if allowed.contains(.surrender) && !splits {
            if let surrender = deviations.surrender(totalRow, dealer: dealerUpCard) {
                advice.surrender = surrender
                if trueCount >= surrender.index {
                    advice.action = .surrender
                    return advice
                }
            } else if basic == .surrender {
                return advice
            }
        }

        // Then a playing departure.
        let withoutSurrender = allowed.subtracting([.surrender])
        let candidates = splits || row == totalRow ? [row] : [row, totalRow]
        if let play = candidates.lazy.compactMap({ deviations.play($0, dealer: dealerUpCard) }).first {
            let action = play.action(trueCount: trueCount)
            if withoutSurrender.contains(action) {
                advice.play = play
                advice.action = action
                return advice
            }
        }
        advice.action = legal(resolve(code, allowed: withoutSurrender), allowed: withoutSurrender)
        return advice
    }

    private func legal(_ action: PlayerAction, allowed: Set<PlayerAction>) -> PlayerAction {
        allowed.contains(action) ? action : .stand
    }

    private func resolve(_ code: StrategyChart.Code, allowed: Set<PlayerAction>) -> PlayerAction {
        switch code {
        case .hit: .hit
        case .stand: .stand
        case .doubleOrHit: allowed.contains(.double) ? .double : .hit
        case .doubleOrStand: allowed.contains(.double) ? .double : .stand
        case .split: .split
        case .splitIfDAS: rules.doubleAfterSplit ? .split : .hit
        case .surrenderOrHit: allowed.contains(.surrender) ? .surrender : .hit
        case .surrenderOrStand: allowed.contains(.surrender) ? .surrender : .stand
        case .surrenderOrSplit: allowed.contains(.surrender) ? .surrender : .split
        }
    }
}
