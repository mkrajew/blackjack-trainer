import Foundation

/// Count-based departures from basic strategy for one counting system, defined as data and transcribed from a named
/// published reference (D11, D16).
///
/// Every set is a JSON file in `Resources/Deviations`. Indices are true counts, compared with the true count the app
/// computes (floored, see ``TrueCount``): a play applies when the true count is at or above its index.
public struct DeviationSet: Hashable, Sendable {
    /// A playing departure: at or above the index play one action, below it another.
    public struct Play: Hashable, Sendable {
        /// Rank in the reference's order of value (insurance is 1 in the Illustrious 18).
        public var order: Int
        public var row: StrategyChart.Row
        public var dealer: Rank
        public var index: Int
        public var atOrAbove: PlayerAction
        public var below: PlayerAction

        public func action(trueCount: Int) -> PlayerAction { trueCount >= index ? atOrAbove : below }
    }

    /// A late surrender departure: surrender at or above the index, otherwise do not surrender.
    public struct Surrender: Hashable, Sendable {
        public var order: Int
        public var row: StrategyChart.Row
        public var dealer: Rank
        public var index: Int
    }

    public var id: String
    public var name: String
    /// Id of the ``CountingSystem`` the indices belong to.
    public var countingSystem: String
    /// Strategy keys of the rule sets the indices are for.
    public var rules: [String]
    public var reference: CountingSystem.Reference
    /// Take insurance at or above this true count.
    public var insuranceIndex: Int
    public var plays: [Play]
    public var surrenders: [Surrender]

    /// The playing departure for this chart row and dealer up card, if there is one.
    public func play(_ row: StrategyChart.Row, dealer: Rank) -> Play? {
        let column = dealer.isTenValued ? Rank.ten : dealer
        return plays.first { $0.row == row && $0.dealer == column }
    }

    /// The surrender departure for this chart row and dealer up card, if there is one.
    public func surrender(_ row: StrategyChart.Row, dealer: Rank) -> Surrender? {
        let column = dealer.isTenValued ? Rank.ten : dealer
        return surrenders.first { $0.row == row && $0.dealer == column }
    }

    /// Decodes and validates a deviation set from JSON.
    public init(jsonData: Data) throws {
        self = try JSONDecoder().decode(DeviationSet.self, from: jsonData)
    }
}

extension DeviationSet: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id, name, countingSystem, trueCount, rules, reference, insurance, plays, surrenders
    }

    private struct InsuranceEntry: Decodable {
        var index: Int
    }

    private struct PlayEntry: Decodable {
        var order: Int
        var hand: String
        var dealer: Rank
        var index: Int
        var atOrAbove: PlayerAction
        var below: PlayerAction
    }

    private struct SurrenderEntry: Decodable {
        var order: Int
        var hand: String
        var dealer: Rank
        var index: Int
    }

    public enum ValidationError: Error, Hashable, Sendable {
        /// The file uses a true count convention other than the app's (floor, D16).
        case trueCountConvention(String)
        case unknownHand(String)
        case duplicate(String)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        countingSystem = try container.decode(String.self, forKey: .countingSystem)
        rules = try container.decode([String].self, forKey: .rules)
        reference = try container.decode(CountingSystem.Reference.self, forKey: .reference)
        insuranceIndex = try container.decode(InsuranceEntry.self, forKey: .insurance).index
        let convention = try container.decode(String.self, forKey: .trueCount)
        do {
            guard convention == "floor" else { throw ValidationError.trueCountConvention(convention) }
            plays = try container.decode([PlayEntry].self, forKey: .plays).map { entry in
                Play(
                    order: entry.order, row: try Self.row(entry.hand), dealer: Self.column(entry.dealer),
                    index: entry.index,
                    atOrAbove: entry.atOrAbove, below: entry.below)
            }
            surrenders = try container.decode([SurrenderEntry].self, forKey: .surrenders).map { entry in
                Surrender(
                    order: entry.order, row: try Self.row(entry.hand), dealer: Self.column(entry.dealer),
                    index: entry.index)
            }
            if let duplicate = Self.firstDuplicate(plays.map { "\($0.row) vs \($0.dealer)" }) {
                throw ValidationError.duplicate(duplicate)
            }
            if let duplicate = Self.firstDuplicate(surrenders.map { "\($0.row) vs \($0.dealer)" }) {
                throw ValidationError.duplicate(duplicate)
            }
        } catch let error as ValidationError {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid deviation set \(id): \(error)")
            )
        }
    }

    /// Parses `hard 16`, `soft 18` or `pair T`.
    private static func row(_ hand: String) throws(ValidationError) -> StrategyChart.Row {
        let parts = hand.split(separator: " ")
        guard parts.count == 2 else { throw .unknownHand(hand) }
        switch parts[0] {
        case "hard":
            if let total = Int(parts[1]), StrategyChart.hardTotals.contains(total) { return .hard(total) }
        case "soft":
            if let total = Int(parts[1]), StrategyChart.softTotals.contains(total) { return .soft(total) }
        case "pair":
            if let rank = Rank(code: String(parts[1])), !rank.isTenValued || rank == .ten { return .pair(rank) }
        default:
            break
        }
        throw .unknownHand(hand)
    }

    /// Jacks, queens and kings share the ten column.
    private static func column(_ dealer: Rank) -> Rank { dealer.isTenValued ? .ten : dealer }

    private static func firstDuplicate(_ keys: [String]) -> String? {
        var seen = Set<String>()
        return keys.first { !seen.insert($0).inserted }
    }
}

extension DeviationSet {
    public enum LoadError: Error, Hashable, Sendable {
        case noDeviations(countingSystem: String, rules: String)
    }

    private static let folder = "Deviations"

    /// Every deviation set shipped in the package.
    public static func builtIn() throws -> [DeviationSet] {
        try ResourceBundle.jsonFiles(in: folder).map { try DeviationSet(jsonData: Data(contentsOf: $0)) }
            .sorted { $0.id < $1.id }
    }

    /// The shipped deviations for a counting system and rules.
    public static func builtIn(countingSystem: String, rules: RuleSet) throws -> DeviationSet {
        let key = rules.strategyKey
        guard let set = try builtIn().first(where: { $0.countingSystem == countingSystem && $0.rules.contains(key) })
        else { throw LoadError.noDeviations(countingSystem: countingSystem, rules: key) }
        return set
    }
}
