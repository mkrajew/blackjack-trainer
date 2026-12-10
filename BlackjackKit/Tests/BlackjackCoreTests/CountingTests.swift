import Foundation
import Testing

@testable import BlackjackCore

@Suite("Counting systems, running count and true count")
struct CountingTests {
    struct RunningCountVector: Decodable, CustomTestStringConvertible {
        let cards: [String]
        let runningCount: Double
        var testDescription: String { cards.joined(separator: ",") }
    }

    struct DecksVector: Decodable, CustomTestStringConvertible {
        let cardsRemaining: Int
        let decks: Double
        var testDescription: String { "\(cardsRemaining) cards" }
    }

    struct TrueCountVector: Decodable, CustomTestStringConvertible {
        let runningCount: Double
        let cardsRemaining: Int
        let trueCount: Int
        var testDescription: String { "RC \(runningCount), \(cardsRemaining) cards" }
    }

    struct VectorFile: Decodable {
        let runningCount: [RunningCountVector]
        let decksRemaining: [DecksVector]
        let trueCount: [TrueCountVector]
    }

    static let file = try? loadVectors("counting", as: VectorFile.self)

    private func fixture(_ name: String) throws -> CountingSystem {
        let url = try #require(
            Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors/CountingSystems"))
        return try CountingSystem(jsonData: Data(contentsOf: url))
    }

    @Test("Hi-Lo ships with its reference and the published tags")
    func hiLo() throws {
        let hiLo = CountingSystem.hiLo
        #expect(hiLo.id == "hi-lo")
        #expect(hiLo.name == "Hi-Lo")
        #expect(hiLo.isBalanced && hiLo.usesTrueCount)
        #expect(hiLo.reference.url == "https://wizardofodds.com/games/blackjack/card-counting/high-low/")
        #expect(Rank.allCases.map { hiLo.tag(for: $0) } == [1, 1, 1, 1, 1, 0, 0, 0, -1, -1, -1, -1, -1])
        #expect(hiLo.initialRunningCount(decks: 6) == 0)
        #expect(try CountingSystem.builtIn().map(\.id) == ["hi-lo"])
        #expect(throws: CountingSystem.LoadError.notFound("ko")) {
            try CountingSystem.builtIn(id: "ko")
        }
    }

    @Test("The vector file loads")
    func vectorFileLoads() throws {
        let file = try loadVectors("counting", as: VectorFile.self)
        #expect(file.runningCount.count >= 5 && file.decksRemaining.count >= 10 && file.trueCount.count >= 10)
    }

    @Test("Hi-Lo running counts match the vectors", arguments: file?.runningCount ?? [])
    func runningCount(_ vector: RunningCountVector) {
        var counter = Counter(system: .hiLo, decks: 6)
        counter.count(cards(vector.cards))
        #expect(counter.runningCount == vector.runningCount)
        #expect(counter.cardsSeen == vector.cards.count)
    }

    @Test("A balanced count over every card of the shoe ends at zero", arguments: [1, 6, 8])
    func fullShoe(decks: Int) throws {
        var shoe = Shoe(decks: decks, generator: SeededGenerator(seed: 11))
        var counter = Counter(system: .hiLo, decks: decks)
        while shoe.cardsRemaining > 0 {
            counter.count(try shoe.deal())
        }
        #expect(counter.runningCount == 0)
        #expect(counter.cardsSeen == 52 * decks)
        counter.reset()
        #expect(counter.cardsSeen == 0 && counter.runningCount == 0)
    }

    @Test("Decks remaining are estimated in half-deck steps", arguments: file?.decksRemaining ?? [])
    func decksRemaining(_ vector: DecksVector) {
        #expect(TrueCount.estimatedDecksRemaining(cardsRemaining: vector.cardsRemaining) == vector.decks)
    }

    @Test("True counts are floored, below zero too", arguments: file?.trueCount ?? [])
    func trueCount(_ vector: TrueCountVector) {
        #expect(
            TrueCount.value(runningCount: vector.runningCount, cardsRemaining: vector.cardsRemaining)
                == vector.trueCount)
    }

    @Test("Floor, not truncation: a true count just below zero is −1")
    func floorNotTruncation() {
        #expect(TrueCount.value(runningCount: -1, decksRemaining: 3) == -1)
        #expect(TrueCount.value(runningCount: -0.5, decksRemaining: 6) == -1)
        #expect(TrueCount.value(runningCount: 2.8, decksRemaining: 1) == 2)
        #expect(TrueCount.value(runningCount: 3, decksRemaining: 1) == 3)
        #expect(TrueCount.exact(runningCount: -1, decksRemaining: 2) == -0.5)
    }

    @Test("A system from a JSON file works with no engine change: unbalanced, with a starting count")
    func unbalancedFixture() throws {
        let system = try fixture("fixture-unbalanced")
        #expect(!system.isBalanced && !system.usesTrueCount)
        #expect(system.initialRunningCount(decks: 1) == 0)
        #expect(system.initialRunningCount(decks: 6) == -20)
        var counter = Counter(system: system, decks: 1)
        counter.count(Card.deck)
        #expect(counter.runningCount == 4)
    }

    @Test("A system from a JSON file works with no engine change: half-point tags and a side count")
    func halvesFixture() throws {
        let system = try fixture("fixture-halves")
        var counter = Counter(system: system, decks: 2)
        counter.count(cards(["2", "5", "9", "A", "A"]))
        #expect(counter.runningCount == 0.5 + 1.5 - 0.5 - 1 - 1)
        #expect(counter.sideCounts == ["aces": 2])
        counter.count(Card.deck)
        #expect(counter.sideCounts["aces"] == 6)
    }

    @Test(
        "Malformed systems are rejected",
        arguments: [
            ("missing tag", #""tags": { "2": 1 }"#),
            (
                "unknown rank",
                #""tags": { "2": 1, "3": 1, "4": 1, "5": 1, "6": 1, "7": 0, "8": 0, "9": 0, "T": -1, "J": -1, "Q": -1, "K": -1, "A": -1, "Z": 0 }"#
            ),
            (
                "not balanced",
                #""tags": { "2": 1, "3": 1, "4": 1, "5": 1, "6": 1, "7": 1, "8": 0, "9": 0, "T": -1, "J": -1, "Q": -1, "K": -1, "A": -1 }"#
            ),
        ]
    )
    func malformed(name: String, tags: String) {
        let json = """
            { "id": "bad", "name": "Bad", "reference": { "source": "test" }, "balanced": true, "usesTrueCount": true, \(tags) }
            """
        #expect(throws: DecodingError.self) {
            try CountingSystem(jsonData: Data(json.utf8))
        }
    }

    @Test("A system survives a JSON round trip")
    func roundTrip() throws {
        let data = try JSONEncoder().encode(CountingSystem.hiLo)
        #expect(try CountingSystem(jsonData: data) == .hiLo)
    }
}
