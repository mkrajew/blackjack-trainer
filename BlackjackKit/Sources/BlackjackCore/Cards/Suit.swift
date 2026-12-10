/// The suit of a playing card. Suits never matter in blackjack; they exist so cards can be drawn and told apart.
///
/// In JSON a suit is its one-letter ``code``: `"c"`, `"d"`, `"h"`, `"s"`.
public enum Suit: String, CaseIterable, Hashable, Sendable {
    case clubs = "c"
    case diamonds = "d"
    case hearts = "h"
    case spades = "s"

    /// One-letter code used in JSON data and test vectors.
    public var code: String { rawValue }

    /// Hearts and diamonds.
    public var isRed: Bool { self == .hearts || self == .diamonds }
}

extension Suit: CustomStringConvertible {
    public var description: String { code }
}

extension Suit: Codable {}
