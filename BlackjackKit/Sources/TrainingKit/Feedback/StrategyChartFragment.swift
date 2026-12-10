import BlackjackCore

/// The piece of the strategy chart shown after a wrong flashcard answer: three rows around the hand's row, every
/// dealer column, the hand's cell highlighted.
///
/// Rows come from the hand's own part of the chart (hard totals, soft totals or pairs), in the range the drill asks
/// (``StrategySituation/hardTotals``, ``StrategySituation/softTotals``, every pair). At the edge of that range the
/// fragment shifts so it still has three rows. Every cell comes from the chart (D4).
public struct StrategyChartFragment: Hashable, Sendable {
    public struct Row: Hashable, Sendable {
        public var row: StrategyChart.Row
        /// One code per dealer column, in ``StrategyChartFragment/columns`` order.
        public var codes: [StrategyChart.Code]
    }

    /// Dealer up cards, 2–9, ten, ace.
    public let columns: [Rank]
    public let rows: [Row]
    /// The hand's row and the dealer's column.
    public let highlightedRow: StrategyChart.Row
    public let highlightedColumn: Rank

    public static let rowCount = 3

    /// - Parameters:
    ///   - row: The hand's chart row, as ``StrategyAdvisor/Advice/row`` gives it.
    ///   - dealer: The dealer's up card; a jack, queen or king is the ten column.
    public init(chart: StrategyChart, row: StrategyChart.Row, dealer: Rank) {
        let family = Self.family(of: row)
        let index = family.firstIndex(of: row) ?? 0
        let count = min(Self.rowCount, family.count)
        let start = min(max(index - 1, 0), family.count - count)
        let shown = family.isEmpty ? [row] : Array(family[start..<start + count])
        columns = StrategyChart.dealerColumns
        rows = shown.map { row in
            Row(row: row, codes: StrategyChart.dealerColumns.map { chart.code(row, dealer: $0) })
        }
        highlightedRow = row
        highlightedColumn = dealer.isTenValued ? .ten : dealer
    }

    /// The rows of the hand's part of the chart, in chart order.
    static func family(of row: StrategyChart.Row) -> [StrategyChart.Row] {
        switch row {
        case .hard(let total):
            let totals = StrategySituation.hardTotals.contains(total) ? StrategySituation.hardTotals : total...total
            return totals.map(StrategyChart.Row.hard)
        case .soft(let total):
            let totals = StrategySituation.softTotals.contains(total) ? StrategySituation.softTotals : total...total
            return totals.map(StrategyChart.Row.soft)
        case .pair:
            return StrategyChart.allRows.filter {
                if case .pair = $0 { true } else { false }
            }
        }
    }
}

/// The one-line rule for a chart row: which play against which dealer cards, e.g. "double against 3–6, hit
/// against 2 and 7–A".
///
/// Built from the chart, not written by hand. Cells are grouped by their main play (``StrategyChart/Code/play``),
/// so "D" and "Ds" are both "double"; the chart fragment above the rule keeps the exact letters.
public struct StrategyRule: Hashable, Sendable {
    public struct Part: Hashable, Sendable {
        public var play: PlayerAction
        /// Runs of neighbouring dealer columns, e.g. `[2...2, 7...ace]` as ranks.
        public var runs: [ClosedRange<Rank>]
    }

    public let row: StrategyChart.Row
    /// The play of the highlighted dealer card comes first; the others follow in column order.
    public let parts: [Part]

    public init(chart: StrategyChart, row: StrategyChart.Row, dealer: Rank) {
        self.row = row
        let columns = StrategyChart.dealerColumns
        let plays = columns.map { chart.code(row, dealer: $0).play }
        var order: [PlayerAction] = []
        for play in plays where !order.contains(play) { order.append(play) }
        let first = chart.code(row, dealer: dealer).play
        order.removeAll { $0 == first }
        order.insert(first, at: 0)
        parts = order.map { play in
            var runs: [ClosedRange<Rank>] = []
            var runStart: Int?
            for index in columns.indices {
                let matches = plays[index] == play
                if matches, runStart == nil { runStart = index }
                if let start = runStart, !matches || index == columns.count - 1 {
                    let end = matches ? index : index - 1
                    runs.append(columns[start]...columns[end])
                    runStart = nil
                }
            }
            return Part(play: play, runs: runs)
        }
    }
}

extension StrategyChart.Code {
    /// The play the code asks for first, before any fallback: "Dh" and "Ds" double, "Ph" splits, "Rh", "Rs" and
    /// "Rp" surrender.
    public var play: PlayerAction {
        switch self {
        case .hit: .hit
        case .stand: .stand
        case .doubleOrHit, .doubleOrStand: .double
        case .split, .splitIfDAS: .split
        case .surrenderOrHit, .surrenderOrStand, .surrenderOrSplit: .surrender
        }
    }
}
