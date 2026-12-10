/// Gives the basic strategy play for a concrete situation: the hand, the dealer's up card and what the rules allow
/// right now.
public struct StrategyAdvisor: Hashable, Sendable {
    /// The chart cell behind a piece of advice, for showing the chart fragment in feedback.
    public struct Advice: Hashable, Sendable {
        public var action: PlayerAction
        public var row: StrategyChart.Row
        public var code: StrategyChart.Code
    }

    public let rules: RuleSet
    public let chart: StrategyChart

    public init(rules: RuleSet, chart: StrategyChart) {
        self.rules = rules
        self.chart = chart
    }

    /// An advisor with the shipped chart for these rules.
    public init(rules: RuleSet = .standard) throws {
        self.init(rules: rules, chart: try StrategyChart.builtIn(for: rules))
    }

    /// The basic strategy play.
    /// - Parameter handsOnSpot: hands the player holds on this spot (more than one after a split).
    public func action(for hand: Hand, dealerUpCard: Rank, handsOnSpot: Int = 1) -> PlayerAction {
        advice(for: hand, dealerUpCard: dealerUpCard, handsOnSpot: handsOnSpot).action
    }

    /// The basic strategy play with the chart cell it comes from.
    ///
    /// A pair that may be split is read from the pair row; any other hand, including a pair that cannot be split
    /// any more, from its hard or soft total. Compound codes fall back as the chart's legend says when doubling,
    /// splitting or surrender is not allowed. A hand that may only stand (split aces) stands.
    public func advice(for hand: Hand, dealerUpCard: Rank, handsOnSpot: Int = 1) -> Advice {
        precondition(hand.cards.count >= 2 && !hand.isBusted, "Advice needs a live hand of two or more cards")
        let allowed = rules.allowedActions(for: hand, handsOnSpot: handsOnSpot)
        let row: StrategyChart.Row
        if let pairRank = hand.pairRank, allowed.contains(.split) {
            row = .pair(pairRank)
        } else {
            row = hand.isSoft ? .soft(hand.total) : .hard(hand.total)
        }
        let code = chart.code(row, dealer: dealerUpCard)
        let action = resolve(code, allowed: allowed)
        return Advice(action: allowed.contains(action) ? action : .stand, row: row, code: code)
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
