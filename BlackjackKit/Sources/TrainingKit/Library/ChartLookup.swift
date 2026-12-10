import BlackjackCore

/// The parts of the strategy chart the Library shows one at a time.
public enum StrategyChartSection: CaseIterable, Hashable, Sendable {
    case hard, soft, pairs

    /// The section's rows in chart order: the two-card hands of ``StrategySituation``.
    public var rows: [StrategyChart.Row] {
        switch self {
        case .hard: StrategyChartFragment.family(of: .hard(StrategySituation.hardTotals.lowerBound))
        case .soft: StrategyChartFragment.family(of: .soft(StrategySituation.softTotals.lowerBound))
        case .pairs: StrategyChartFragment.family(of: .pair(.two))
        }
    }
}

/// One cell of the chart as the Library explains it: an example hand, the chart's code and the play the advisor
/// gives at the user's table, which differs from the code's first choice when the rules do not allow it.
public struct StrategyChartLookup: Hashable, Sendable {
    public let row: StrategyChart.Row
    /// The dealer column: two to nine, ten or ace.
    public let dealer: Rank
    /// Two cards that make the row.
    public let cards: [Card]
    public let code: StrategyChart.Code
    public let action: PlayerAction

    public init(advisor: StrategyAdvisor, row: StrategyChart.Row, dealer: Rank) {
        // A fixed seed: the same cell always shows the same example.
        var generator = SeededGenerator(seed: 1)
        let cards = StrategyFlashcardsDrill.cards(for: row, using: &generator)
        let advice = advisor.advice(for: Hand(cards), dealerUpCard: dealer)
        self.row = row
        self.dealer = dealer
        self.cards = cards
        code = advisor.chart.code(row, dealer: dealer)
        action = advice.action
    }

    /// The rules do not allow what the code asks for first, so the table's play is its fallback.
    public var isFallback: Bool { action != code.play }
}
