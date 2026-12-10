import BlackjackCore

extension Rank {
    /// The four ten-valued ranks.
    static let tens: [Rank] = [.ten, .jack, .queen, .king]
}

extension RandomNumberGenerator {
    /// A random element; the array must not be empty.
    mutating func pick<Element>(_ elements: [Element]) -> Element {
        elements[uniform(below: elements.count)]
    }

    mutating func int(in range: ClosedRange<Int>) -> Int {
        range.lowerBound + uniform(below: range.count)
    }

    /// A card of this rank in a random suit; a ten stands for any ten-valued rank.
    mutating func card(_ rank: Rank) -> Card {
        Card(rank == .ten ? pick(Rank.tens) : rank, pick(Suit.allCases))
    }

    /// A card worth this much in a total: 2–9, any ten-valued card for 10, an ace for 1.
    mutating func card(value: Int) -> Card {
        card(value == 1 ? .ace : Rank(rawValue: value)!)
    }

    /// The elements in random order.
    mutating func shuffled<Element>(_ elements: [Element]) -> [Element] {
        var copy = elements
        copy.reproducibleShuffle(using: &self)
        return copy
    }
}
