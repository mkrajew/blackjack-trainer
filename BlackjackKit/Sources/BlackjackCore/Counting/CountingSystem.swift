import Foundation

/// A card counting system, defined as data.
///
/// Every system is a JSON file in `Resources/CountingSystems`; adding a file adds a system, with no engine change.
/// The file names the published reference its values come from (D11).
public struct CountingSystem: Hashable, Sendable {
    /// Where a system's values come from.
    public struct Reference: Codable, Hashable, Sendable {
        public var source: String
        public var url: String?
        /// Date the values were checked against the source, `YYYY-MM-DD`.
        public var checked: String?
        /// Further sources that agree.
        public var also: String?
    }

    /// The starting running count of an unbalanced system: `perDeck × decks + constant`.
    public struct InitialRunningCount: Codable, Hashable, Sendable {
        public var perDeck: Double
        public var constant: Double

        public static let zero = InitialRunningCount(perDeck: 0, constant: 0)
    }

    /// A count kept next to the running count, such as aces for Hi-Opt II.
    public struct SideCount: Codable, Hashable, Sendable {
        public var id: String
        public var ranks: [Rank]
    }

    public enum ValidationError: Error, Hashable, Sendable {
        case emptyID
        case unknownRank(String)
        case missingTag(Rank)
        /// `balanced` says the tags of a deck sum to zero, but they sum to this.
        case notBalanced(deckSum: Double)
        /// `balanced` says the tags do not sum to zero, but they do.
        case balanced
    }

    public var id: String
    public var name: String
    public var reference: Reference
    /// The tags of a full deck sum to zero.
    public var isBalanced: Bool
    /// Bets and plays use the true count (running count per deck remaining) rather than the running count.
    public var usesTrueCount: Bool
    public var initialRunningCount: InitialRunningCount
    public var sideCounts: [SideCount]
    private var tags: [Rank: Double]

    /// The value added to the running count when a card of this rank is seen.
    public func tag(for rank: Rank) -> Double { tags[rank] ?? 0 }

    /// Running count at the start of a shoe of `decks` decks; zero for balanced systems.
    public func initialRunningCount(decks: Int) -> Double {
        initialRunningCount.perDeck * Double(decks) + initialRunningCount.constant
    }

    /// Decodes and validates a system from JSON.
    public init(jsonData: Data) throws {
        self = try JSONDecoder().decode(CountingSystem.self, from: jsonData)
    }

    private func validate() throws(ValidationError) {
        guard !id.isEmpty else { throw .emptyID }
        for rank in Rank.allCases where tags[rank] == nil {
            throw .missingTag(rank)
        }
        let deckSum = Rank.allCases.reduce(0) { $0 + 4 * tag(for: $1) }
        if isBalanced && deckSum != 0 { throw .notBalanced(deckSum: deckSum) }
        if !isBalanced && deckSum == 0 { throw .balanced }
    }
}

extension CountingSystem: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, name, reference, tags, sideCounts, initialRunningCount
        case isBalanced = "balanced"
        case usesTrueCount
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        reference = try container.decode(Reference.self, forKey: .reference)
        isBalanced = try container.decode(Bool.self, forKey: .isBalanced)
        usesTrueCount = try container.decode(Bool.self, forKey: .usesTrueCount)
        initialRunningCount =
            try container.decodeIfPresent(InitialRunningCount.self, forKey: .initialRunningCount) ?? .zero
        sideCounts = try container.decodeIfPresent([SideCount].self, forKey: .sideCounts) ?? []
        var tags: [Rank: Double] = [:]
        for (code, value) in try container.decode([String: Double].self, forKey: .tags) {
            guard let rank = Rank(code: code) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .tags, in: container, debugDescription: "\(ValidationError.unknownRank(code))")
            }
            tags[rank] = value
        }
        self.tags = tags
        do {
            try validate()
        } catch {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Invalid counting system \(id): \(error)")
            )
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(reference, forKey: .reference)
        try container.encode(isBalanced, forKey: .isBalanced)
        try container.encode(usesTrueCount, forKey: .usesTrueCount)
        try container.encode(initialRunningCount, forKey: .initialRunningCount)
        try container.encode(sideCounts, forKey: .sideCounts)
        let codes = Dictionary(uniqueKeysWithValues: tags.map { ($0.key.code, $0.value) })
        try container.encode(codes, forKey: .tags)
    }
}

extension CountingSystem {
    public enum LoadError: Error, Hashable, Sendable {
        case notFound(String)
    }

    private static let folder = "Resources/CountingSystems"

    /// Every system shipped in the package, sorted by name.
    public static func builtIn() throws -> [CountingSystem] {
        let urls = Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: folder) ?? []
        return try urls.map { try CountingSystem(jsonData: Data(contentsOf: $0)) }.sorted { $0.name < $1.name }
    }

    /// The shipped system with this id (its file name without `.json`).
    public static func builtIn(id: String) throws -> CountingSystem {
        guard let url = Bundle.module.url(forResource: id, withExtension: "json", subdirectory: folder) else {
            throw LoadError.notFound(id)
        }
        return try CountingSystem(jsonData: Data(contentsOf: url))
    }

    /// Hi-Lo, the app's first counting system.
    public static var hiLo: CountingSystem {
        // The file ships with the package and is checked by the tests, so a failure here is a build defect.
        try! builtIn(id: "hi-lo")
    }
}
