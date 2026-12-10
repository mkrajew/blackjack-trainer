import Foundation

/// A basic strategy chart, defined as data and transcribed from a named published reference (D11, D16).
///
/// Every chart is a JSON file in `Resources/Strategy`. It lists the rule sets it is for (by
/// ``RuleSet/strategyKey``), and holds one row per hard total (4–21), soft total (12–21) and pair, with a cell for
/// each dealer up card from 2 to ace.
public struct StrategyChart: Hashable, Sendable {
    /// A chart cell. Compound codes say what to do when the first choice is not allowed.
    public enum Code: String, Codable, CaseIterable, Hashable, Sendable {
        case hit = "H"
        case stand = "S"
        /// Double if allowed, otherwise hit.
        case doubleOrHit = "Dh"
        /// Double if allowed, otherwise stand.
        case doubleOrStand = "Ds"
        case split = "P"
        /// Split if double after split is allowed, otherwise hit.
        case splitIfDAS = "Ph"
        /// Surrender if allowed, otherwise hit.
        case surrenderOrHit = "Rh"
        /// Surrender if allowed, otherwise stand.
        case surrenderOrStand = "Rs"
        /// Surrender if allowed, otherwise split.
        case surrenderOrSplit = "Rp"
    }

    /// A chart row.
    public enum Row: Hashable, Sendable {
        case hard(Int)
        case soft(Int)
        /// A pair, by ``Hand/pairRank`` (``Rank/ten`` for any two ten-valued cards).
        case pair(Rank)
    }

    public enum ValidationError: Error, Hashable, Sendable {
        case dealerColumns
        case missingRow(Row)
        case unexpectedRow(String)
        case rowLength(Row)
    }

    public static let hardTotals = 4...21
    public static let softTotals = 12...21
    /// Dealer up cards in column order: 2–9, ten, ace.
    public static let dealerColumns: [Rank] = [.two, .three, .four, .five, .six, .seven, .eight, .nine, .ten, .ace]

    public var id: String
    public var name: String
    /// Strategy keys of the rule sets this chart is for.
    public var rules: [String]
    public var reference: CountingSystem.Reference
    private var cells: [Row: [Code]]

    /// The cell for a row and a dealer up card. Jacks, queens and kings use the ten column.
    public func code(_ row: Row, dealer: Rank) -> Code {
        let column = dealer.isTenValued ? Rank.ten : dealer
        guard let rowCells = cells[row], let index = Self.dealerColumns.firstIndex(of: column) else {
            preconditionFailure("A validated chart has every row and column")
        }
        return rowCells[index]
    }

    /// Every row of a complete chart.
    public static var allRows: [Row] {
        hardTotals.map(Row.hard) + softTotals.map(Row.soft)
            + Rank.allCases.filter { !$0.isTenValued || $0 == .ten }.map(Row.pair)
    }

    /// Decodes and validates a chart from JSON.
    public init(jsonData: Data) throws {
        self = try JSONDecoder().decode(StrategyChart.self, from: jsonData)
    }
}

extension StrategyChart: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id, name, rules, reference, dealer, hard, soft, pairs
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        rules = try container.decode([String].self, forKey: .rules)
        reference = try container.decode(CountingSystem.Reference.self, forKey: .reference)
        do {
            let dealer = try container.decode([Rank].self, forKey: .dealer)
            guard dealer == Self.dealerColumns else { throw ValidationError.dealerColumns }
            var cells: [Row: [Code]] = [:]
            for (key, row) in try container.decode([String: [Code]].self, forKey: .hard) {
                guard let total = Int(key) else { throw ValidationError.unexpectedRow("hard \(key)") }
                cells[.hard(total)] = row
            }
            for (key, row) in try container.decode([String: [Code]].self, forKey: .soft) {
                guard let total = Int(key) else { throw ValidationError.unexpectedRow("soft \(key)") }
                cells[.soft(total)] = row
            }
            for (key, row) in try container.decode([String: [Code]].self, forKey: .pairs) {
                guard let rank = Rank(code: key) else { throw ValidationError.unexpectedRow("pair \(key)") }
                cells[.pair(rank)] = row
            }
            for row in Self.allRows {
                guard let rowCells = cells[row] else { throw ValidationError.missingRow(row) }
                guard rowCells.count == Self.dealerColumns.count else { throw ValidationError.rowLength(row) }
            }
            guard cells.count == Self.allRows.count else { throw ValidationError.unexpectedRow("extra row") }
            self.cells = cells
        } catch let error as ValidationError {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid strategy chart \(id): \(error)")
            )
        }
    }
}

extension StrategyChart {
    public enum LoadError: Error, Hashable, Sendable {
        case notFound(String)
        case noChart(forRules: String)
    }

    private static let folder = "Strategy"

    /// Every chart shipped in the package.
    public static func builtIn() throws -> [StrategyChart] {
        try ResourceBundle.jsonFiles(in: folder).map { try StrategyChart(jsonData: Data(contentsOf: $0)) }
            .sorted { $0.id < $1.id }
    }

    /// The shipped chart for these rules.
    public static func builtIn(for rules: RuleSet) throws -> StrategyChart {
        guard let chart = try builtIn().first(where: { $0.rules.contains(rules.strategyKey) }) else {
            throw LoadError.noChart(forRules: rules.strategyKey)
        }
        return chart
    }
}
