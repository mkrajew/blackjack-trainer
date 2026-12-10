/// The rank of a playing card.
///
/// The raw value is the rank's position from two (2) to ace (14), so ranks sort in the usual order.
/// In JSON a rank is its one-character ``code``: `"2"` … `"9"`, `"T"`, `"J"`, `"Q"`, `"K"`, `"A"`.
public enum Rank: Int, CaseIterable, Comparable, Hashable, Sendable {
    case two = 2
    case three
    case four
    case five
    case six
    case seven
    case eight
    case nine
    case ten
    case jack
    case queen
    case king
    case ace

    /// The rank's value in a blackjack total. An ace counts 1 here; whether it can count 11 is decided by the hand.
    public var value: Int {
        switch self {
        case .ace: 1
        case .jack, .queen, .king: 10
        default: rawValue
        }
    }

    /// Ten, jack, queen and king: the ranks a strategy chart writes as `T`.
    public var isTenValued: Bool { value == 10 }

    /// One-character code used in JSON data and test vectors.
    public var code: String {
        switch self {
        case .ten: "T"
        case .jack: "J"
        case .queen: "Q"
        case .king: "K"
        case .ace: "A"
        default: String(rawValue)
        }
    }

    /// Creates a rank from its ``code``. `"10"` is accepted as another spelling of `"T"`.
    public init?(code: String) {
        if code == "10" {
            self = .ten
            return
        }
        guard let rank = Rank.allCases.first(where: { $0.code == code.uppercased() }) else { return nil }
        self = rank
    }

    public static func < (lhs: Rank, rhs: Rank) -> Bool { lhs.rawValue < rhs.rawValue }
}

extension Rank: CustomStringConvertible {
    public var description: String { code }
}

extension Rank: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let code = try container.decode(String.self)
        guard let rank = Rank(code: code) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown rank code \"\(code)\"")
        }
        self = rank
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(code)
    }
}
