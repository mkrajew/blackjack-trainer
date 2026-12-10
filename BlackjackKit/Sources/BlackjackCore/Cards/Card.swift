/// A playing card.
///
/// In JSON a card is its two-character ``code``, rank then suit: `"Ah"` is the ace of hearts, `"Ts"` the ten of
/// spades.
public struct Card: Hashable, Sendable {
    public let rank: Rank
    public let suit: Suit

    public init(_ rank: Rank, _ suit: Suit) {
        self.rank = rank
        self.suit = suit
    }

    /// Rank code followed by suit code, e.g. `"Ah"`.
    public var code: String { rank.code + suit.code }

    /// Creates a card from its ``code``. `"10h"` is accepted as another spelling of `"Th"`.
    public init?(code: String) {
        guard let suitCharacter = code.last, let suit = Suit(rawValue: String(suitCharacter).lowercased()),
            let rank = Rank(code: String(code.dropLast()))
        else { return nil }
        self.init(rank, suit)
    }

    /// The 52 cards of one deck, by suit (clubs, diamonds, hearts, spades) and by rank within a suit.
    public static let deck: [Card] = Suit.allCases.flatMap { suit in Rank.allCases.map { Card($0, suit) } }
}

extension Card: CustomStringConvertible {
    public var description: String { code }
}

extension Card: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let code = try container.decode(String.self)
        guard let card = Card(code: code) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown card code \"\(code)\"")
        }
        self = card
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(code)
    }
}
