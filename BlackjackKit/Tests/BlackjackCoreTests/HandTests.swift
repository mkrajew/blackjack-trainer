import Testing

@testable import BlackjackCore

@Suite("Hand")
struct HandTests {
    struct Vector: Decodable, CustomTestStringConvertible {
        let cards: [String]
        let fromSplit: Bool?
        let total: Int
        let soft: Bool
        let pair: Bool
        let pairRank: Rank?
        let blackjack: Bool
        let busted: Bool

        var testDescription: String { cards.joined(separator: ",") + (fromSplit == true ? " (split)" : "") }
    }

    struct VectorFile: Decodable {
        let vectors: [Vector]
    }

    static let vectors: [Vector] = (try? loadVectors("hands", as: VectorFile.self).vectors) ?? []

    @Test("The vector file loads")
    func vectorFileLoads() throws {
        #expect(try loadVectors("hands", as: VectorFile.self).vectors.count == Self.vectors.count)
        #expect(Self.vectors.count >= 20)
    }

    @Test("Totals, soft, pair, blackjack and bust match the vectors", arguments: vectors)
    func vector(_ vector: Vector) {
        let hand = Hand(cards(vector.cards), isFromSplit: vector.fromSplit ?? false)
        #expect(hand.total == vector.total)
        #expect(hand.isSoft == vector.soft)
        #expect(hand.isPair == vector.pair)
        #expect(hand.pairRank == vector.pairRank)
        #expect(hand.isBlackjack == vector.blackjack)
        #expect(hand.isBusted == vector.busted)
    }

    @Test("Adding cards updates the total")
    func adding() throws {
        var hand = Hand(cards(["A", "6"]))
        #expect(hand.total == 17 && hand.isSoft)
        hand.add(try #require(Card(code: "9h")))
        #expect(hand.total == 16 && !hand.isSoft)
        #expect(hand.description == "Ac 6d 9h")
    }

    @Test("Splitting a pair makes two one-card hands that cannot be blackjack")
    func split() throws {
        let (first, second) = Hand(cards(["A", "A"])).split()
        #expect(first.cards.count == 1 && second.cards.count == 1)
        #expect(first.isFromSplit && second.isFromSplit)
        #expect(first.isSplitAces && second.isSplitAces)
        var withTen = first
        withTen.add(try #require(Card(code: "Kd")))
        #expect(withTen.total == 21)
        #expect(!withTen.isBlackjack)

        let (eight, _) = Hand(cards(["8", "8"])).split()
        #expect(!eight.isSplitAces)
    }

    @Test("Doubling takes one card and marks the hand; surrender marks it too")
    func doubleAndSurrender() throws {
        var hand = Hand(cards(["6", "5"]))
        hand.double(with: try #require(Card(code: "Tc")))
        #expect(hand.isDoubled)
        #expect(hand.total == 21)

        var other = Hand(cards(["T", "6"]))
        other.surrender()
        #expect(other.isSurrendered)
    }
}
