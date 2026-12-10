import BlackjackCore

/// A two-card decision the strategy flashcards train: a chart row against a dealer up card.
///
/// The list is derived from the chart, so it cannot drift from it: hard 5–19 (no other hard total is a two-card
/// hand that is not a pair), soft 13–20 (A-2 to A-9) and the ten pairs, each against the ten dealer columns.
/// That is 330 situations for any complete chart.
public struct StrategySituation: Hashable, Sendable, Identifiable {
    /// The groups that join the flashcards one after another (D18 C1).
    public enum Category: String, CaseIterable, Codable, Hashable, Sendable {
        case hard, soft, pairs
        /// Every cell whose code starts with surrender, whatever its row, so surrender is learned as its own
        /// step and its cells are not part of the other categories.
        case surrender
    }

    public static let hardTotals = 5...19
    public static let softTotals = 13...20

    public let row: StrategyChart.Row
    /// The dealer column: two to nine, ten (for every ten-valued card) or ace.
    public let dealer: Rank
    public let category: Category

    /// A stable key for mastery records, e.g. `hard-16-vs-T`, `soft-18-vs-9`, `pair-8-vs-A`.
    public var id: String {
        let rowKey =
            switch row {
            case .hard(let total): "hard-\(total)"
            case .soft(let total): "soft-\(total)"
            case .pair(let rank): "pair-\(rank.code)"
            }
        return "\(rowKey)-vs-\(dealer.code)"
    }

    /// Every situation of the chart, row by row in chart order.
    public static func all(in chart: StrategyChart) -> [StrategySituation] {
        let rows =
            hardTotals.map(StrategyChart.Row.hard) + softTotals.map(StrategyChart.Row.soft)
            + StrategyChart.allRows.filter {
                if case .pair = $0 { true } else { false }
            }
        return rows.flatMap { row in
            StrategyChart.dealerColumns.map { dealer in
                let category: Category =
                    switch (chart.code(row, dealer: dealer), row) {
                    case (.surrenderOrHit, _), (.surrenderOrStand, _), (.surrenderOrSplit, _): .surrender
                    case (_, .hard): .hard
                    case (_, .soft): .soft
                    case (_, .pair): .pairs
                    }
                return StrategySituation(row: row, dealer: dealer, category: category)
            }
        }
    }
}
