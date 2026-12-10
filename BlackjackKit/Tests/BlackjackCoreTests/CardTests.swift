import Foundation
import Testing

@testable import BlackjackCore

@Suite("Rank, Suit and Card")
struct CardTests {
    @Test("Blackjack values: ace counts 1, faces count 10")
    func rankValues() {
        #expect(Rank.allCases.map(\.value) == [2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1])
        #expect(Rank.allCases.filter(\.isTenValued) == [.ten, .jack, .queen, .king])
    }

    @Test("Rank codes round-trip, and 10 is read as T")
    func rankCodes() {
        #expect(Rank.allCases.map(\.code).joined() == "23456789TJQKA")
        for rank in Rank.allCases {
            #expect(Rank(code: rank.code) == rank)
        }
        #expect(Rank(code: "10") == .ten)
        #expect(Rank(code: "a") == .ace)
        #expect(Rank(code: "1") == nil)
        #expect(Rank(code: "X") == nil)
    }

    @Test("Ranks sort from two to ace")
    func rankOrder() {
        #expect(Rank.allCases.sorted() == Rank.allCases)
        #expect(Rank.ace > Rank.king)
    }

    @Test("Card codes round-trip")
    func cardCodes() {
        for card in Card.deck {
            #expect(Card(code: card.code) == card)
        }
        #expect(Card(code: "Ah") == Card(.ace, .hearts))
        #expect(Card(code: "10s") == Card(.ten, .spades))
        #expect(Card(code: "Tx") == nil)
        #expect(Card(code: "") == nil)
        #expect(Card(.queen, .diamonds).description == "Qd")
    }

    @Test("A deck has 52 different cards, 4 of each rank and 13 of each suit")
    func deck() {
        #expect(Card.deck.count == 52)
        #expect(Set(Card.deck).count == 52)
        for rank in Rank.allCases {
            #expect(Card.deck.filter { $0.rank == rank }.count == 4)
        }
        for suit in Suit.allCases {
            #expect(Card.deck.filter { $0.suit == suit }.count == 13)
        }
        #expect(Suit.allCases.filter(\.isRed) == [.diamonds, .hearts])
    }

    @Test("Cards and ranks are JSON strings")
    func json() throws {
        let cards = [Card(.ace, .hearts), Card(.ten, .spades), Card(.two, .clubs)]
        let data = try JSONEncoder().encode(cards)
        #expect(String(decoding: data, as: UTF8.self) == #"["Ah","Ts","2c"]"#)
        #expect(try JSONDecoder().decode([Card].self, from: data) == cards)
        #expect(try JSONDecoder().decode([Rank].self, from: Data(#"["T","10","A"]"#.utf8)) == [.ten, .ten, .ace])
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode([Card].self, from: Data(#"["Zz"]"#.utf8))
        }
    }
}
