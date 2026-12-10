import Testing

@testable import BlackjackCore

@Suite("Shoe")
struct ShoeTests {
    private func dealAll(_ shoe: inout Shoe) throws -> [Card] {
        var cards: [Card] = []
        while shoe.cardsRemaining > 0 {
            cards.append(try shoe.deal())
        }
        return cards
    }

    @Test("A fresh shoe of N decks holds 52·N cards, 4·N of each rank and N of each card", arguments: [1, 2, 6, 8])
    func composition(decks: Int) throws {
        var shoe = Shoe(decks: decks, generator: SeededGenerator(seed: 1))
        #expect(shoe.totalCards == 52 * decks)
        #expect(shoe.cardsRemaining == 52 * decks)
        #expect(shoe.decksRemaining == Double(decks))
        let cards = try dealAll(&shoe)
        for rank in Rank.allCases {
            #expect(cards.filter { $0.rank == rank }.count == 4 * decks)
        }
        for card in Card.deck {
            #expect(cards.filter { $0 == card }.count == decks)
        }
    }

    @Test("The same seed deals the same cards; another seed does not")
    func reproducible() throws {
        var first = Shoe(decks: 6, generator: SeededGenerator(seed: 2026))
        var second = Shoe(decks: 6, generator: SeededGenerator(seed: 2026))
        var other = Shoe(decks: 6, generator: SeededGenerator(seed: 2027))
        let a = try dealAll(&first)
        #expect(a == (try dealAll(&second)))
        #expect(a != (try dealAll(&other)))
        // Pinned so CI on Linux checks the same order as macOS.
        #expect(a.prefix(12).map(\.code) == ["9c", "5s", "Ks", "3d", "Jh", "4d", "7h", "Kh", "Qs", "6d", "6s", "Kc"])
    }

    @Test("6 decks at 75 % penetration: the cut card comes out after 234 cards")
    func cutCard() throws {
        var shoe = Shoe(decks: 6, mode: .cutCard(penetration: 0.75), generator: SeededGenerator(seed: 3))
        #expect(shoe.cutCardPosition == 234)
        for _ in 0..<233 {
            _ = try shoe.deal()
        }
        #expect(!shoe.needsShuffle)
        _ = try shoe.deal()
        #expect(shoe.needsShuffle)
        shoe.endRound()
        #expect(shoe.needsShuffle)
        #expect(shoe.discards.count == 234)
        #expect(shoe.cardsRemaining == 78)
        #expect(shoe.decksRemaining == 1.5)
    }

    @Test("Ending a round moves the table to the discard tray in dealing order")
    func endRound() throws {
        var shoe = Shoe(decks: 1, generator: SeededGenerator(seed: 4))
        let dealt = [try shoe.deal(), try shoe.deal(), try shoe.deal()]
        #expect(shoe.inPlay == dealt)
        #expect(shoe.cardsDealt == 3)
        shoe.endRound()
        #expect(shoe.inPlay.isEmpty)
        #expect(shoe.discards == dealt)
        #expect(shoe.cardsDealt == 3)
        #expect(shoe.totalCards == 52)
    }

    @Test("Shuffling gathers every card and resets the cut card")
    func shuffle() throws {
        var shoe = Shoe(decks: 2, generator: SeededGenerator(seed: 5))
        for _ in 0..<90 {
            _ = try shoe.deal()
        }
        shoe.endRound()
        _ = try shoe.deal()
        shoe.shuffle()
        #expect(shoe.cardsRemaining == 104)
        #expect(shoe.cardsDealt == 0)
        #expect(shoe.inPlay.isEmpty && shoe.discards.isEmpty)
        #expect(!shoe.needsShuffle)
        let cards = try dealAll(&shoe)
        #expect(cards.count == 104)
        #expect(Set(cards) == Set(Card.deck))
    }

    @Test("CSM mode: a round's cards go back in at once and the shoe never needs a shuffle")
    func continuousShuffle() throws {
        var shoe = Shoe(decks: 6, mode: .continuousShuffle, generator: SeededGenerator(seed: 6))
        #expect(shoe.cutCardPosition == nil)
        for _ in 0..<500 {
            for _ in 0..<12 {
                _ = try shoe.deal()
            }
            #expect(shoe.cardsRemaining == 312 - 12)
            shoe.endRound()
            #expect(shoe.cardsRemaining == 312)
            #expect(shoe.discards.isEmpty)
            #expect(!shoe.needsShuffle)
        }
        let cards = try dealAll(&shoe)
        for card in Card.deck {
            #expect(cards.filter { $0 == card }.count == 6)
        }
    }

    @Test("A stacked shoe deals in the given order, then throws when empty")
    func stacked() throws {
        let order = ["Ah", "Td", "6c", "Ks"].compactMap(Card.init(code:))
        var shoe = Shoe(stacked: order)
        #expect(shoe.decks == 1)
        #expect(try dealAll(&shoe) == order)
        #expect(throws: Shoe.Error.empty) {
            try shoe.deal()
        }
    }

    @Test("Penetration rounds to the nearest card", arguments: [(0.5, 26), (0.66, 34), (1.0, 52)])
    func penetration(penetration: Double, position: Int) {
        let shoe = Shoe(decks: 1, mode: .cutCard(penetration: penetration), generator: SeededGenerator(seed: 8))
        #expect(shoe.cutCardPosition == position)
    }
}
