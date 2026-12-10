import Foundation
import Testing

@testable import BlackjackCore

@Suite("Deviations: Illustrious 18 and Fab 4")
struct DeviationTests {
    struct Vector: Decodable, CustomTestStringConvertible {
        let rules: String
        let hand: [String]
        let dealer: Rank
        let tc: Int?
        let runningCount: Double?
        let cardsRemaining: Int?
        let expected: String
        let note: String?

        var trueCount: Int? {
            if let tc { return tc }
            guard let runningCount, let cardsRemaining else { return nil }
            return TrueCount.value(runningCount: runningCount, cardsRemaining: cardsRemaining)
        }

        var testDescription: String {
            let count =
                tc.map { "TC \($0)" } ?? runningCount.map { "RC \($0), \(cardsRemaining ?? 0) cards" } ?? "no TC"
            return "\(hand.joined(separator: ",")) vs \(dealer), \(count)"
        }
    }

    struct InsuranceVector: Decodable, CustomTestStringConvertible {
        let tc: Int?
        let expected: Bool
        var testDescription: String { tc.map { "TC \($0)" } ?? "no TC" }
    }

    struct VectorFile: Decodable {
        let vectors: [Vector]
        let insurance: [InsuranceVector]
    }

    static let file = try? loadVectors("deviations-hi-lo-6D-S17-DAS-LS", as: VectorFile.self)
    static let letters: [PlayerAction: String] = [.hit: "H", .stand: "S", .double: "D", .split: "P", .surrender: "R"]

    @Test("The shipped set names its reference, uses floor and holds the Illustrious 18 and Fab 4")
    func shippedSet() throws {
        let set = try DeviationSet.builtIn(countingSystem: "hi-lo", rules: .standard)
        #expect(set.id == "hi-lo-illustrious-18-fab-4")
        #expect(set.reference.source.contains("Blackjack Attack"))
        #expect(set.insuranceIndex == 3)
        #expect(set.plays.count == 17)
        #expect(set.surrenders.count == 4)
        #expect((set.plays.map(\.order) + [1]).sorted() == Array(1...18))
        #expect(set.surrenders.map(\.order).sorted() == Array(1...4))
        var h17 = RuleSet.standard
        h17.dealerHitsSoft17 = true
        #expect(throws: DeviationSet.LoadError.noDeviations(countingSystem: "hi-lo", rules: "6D-H17-DAS-LS")) {
            try DeviationSet.builtIn(countingSystem: "hi-lo", rules: h17)
        }
    }

    @Test("Each index play has basic strategy on one side of its index")
    func consistentWithChart() throws {
        let set = try DeviationSet.builtIn(countingSystem: "hi-lo", rules: .standard)
        let chart = try StrategyChart.builtIn(for: .standard)
        let basic: [StrategyChart.Code: PlayerAction] = [
            .hit: .hit, .stand: .stand, .doubleOrHit: .double, .split: .split, .surrenderOrHit: .hit,
        ]
        for play in set.plays {
            let action = try #require(basic[chart.code(play.row, dealer: play.dealer)])
            #expect(action == play.atOrAbove || action == play.below, "\(play.row) vs \(play.dealer)")
        }
    }

    @Test("The vector file loads")
    func vectorFileLoads() throws {
        let file = try loadVectors("deviations-hi-lo-6D-S17-DAS-LS", as: VectorFile.self)
        #expect(file.vectors.count >= 80)
        #expect(file.insurance.count == 4)
    }

    @Test("Plays at index − 1, index and index + 1 match the vectors", arguments: file?.vectors ?? [])
    func vector(_ vector: Vector) throws {
        let rules = RuleSet.standard
        try #require(vector.rules == rules.strategyKey)
        let advisor = try StrategyAdvisor(rules: rules)
        let action = advisor.action(
            for: Hand(cards(vector.hand)), dealerUpCard: vector.dealer, trueCount: vector.trueCount)
        #expect(Self.letters[action] == vector.expected, "\(vector.note ?? "")")
    }

    @Test("Insurance at a true count of +3 or more", arguments: file?.insurance ?? [])
    func insurance(_ vector: InsuranceVector) throws {
        #expect(try StrategyAdvisor().takesInsurance(trueCount: vector.tc) == vector.expected)
    }

    @Test("Advice says which departure changed the play")
    func adviceExplains() throws {
        let advisor = try StrategyAdvisor()
        let stand = advisor.advice(for: Hand(cards(["T", "2", "4"])), dealerUpCard: .ten, trueCount: 0)
        #expect(stand.action == .stand && stand.basicAction == .hit && stand.isDeviation)
        #expect(stand.play?.index == 0)
        let surrender = advisor.advice(for: Hand(cards(["T", "4"])), dealerUpCard: .ten, trueCount: 3)
        #expect(surrender.action == .surrender && surrender.surrender?.index == 3)
        let basic = advisor.advice(for: Hand(cards(["T", "2"])), dealerUpCard: .two, trueCount: 2)
        #expect(!basic.isDeviation && basic.play?.index == 3)
    }

    @Test("Without a counting system the advisor plays basic strategy")
    func noDeviations() throws {
        let advisor = try StrategyAdvisor(rules: .standard, countingSystem: nil)
        #expect(advisor.deviations == nil)
        #expect(advisor.action(for: Hand(cards(["T", "2", "4"])), dealerUpCard: .ten, trueCount: 5) == .hit)
        #expect(!advisor.takesInsurance(trueCount: 8))
    }

    @Test(
        "Malformed deviation sets are rejected",
        arguments: [
            #""trueCount": "truncate""#,
            #""plays": [{ "order": 2, "hand": "hard 30", "dealer": "T", "index": 0, "atOrAbove": "stand", "below": "hit" }]"#,
            #""plays": [{ "order": 2, "hand": "hard 16", "dealer": "T", "index": 0, "atOrAbove": "stand", "below": "hit" }, { "order": 3, "hand": "hard 16", "dealer": "K", "index": 1, "atOrAbove": "stand", "below": "hit" }]"#,
        ]
    )
    func malformed(field: String) {
        var fields = [
            #""id": "bad", "name": "Bad", "countingSystem": "hi-lo", "rules": ["6D-S17-DAS-LS"]"#,
            #""reference": { "source": "test" }, "insurance": { "index": 3 }, "surrenders": []"#,
        ]
        if !field.hasPrefix(#""trueCount""#) { fields.append(#""trueCount": "floor""#) }
        if !field.hasPrefix(#""plays""#) { fields.append(#""plays": []"#) }
        fields.append(field)
        let json = "{ " + fields.joined(separator: ", ") + " }"
        #expect(throws: DecodingError.self) {
            try DeviationSet(jsonData: Data(json.utf8))
        }
    }

    @Test("Playing deviations in real rounds only ever picks an allowed action")
    func playsRounds() throws {
        let advisor = try StrategyAdvisor()
        var shoe = Shoe(decks: 6, generator: SeededGenerator(seed: 23))
        var counter = Counter(system: .hiLo, decks: 6)
        for _ in 0..<5_000 {
            if shoe.needsShuffle {
                shoe.shuffle()
                counter.reset()
            }
            var round = try Round(rules: .standard, shoe: shoe, bets: [1])
            var seen = round.revealedCards.count
            counter.count(round.revealedCards)
            func trueCount() -> Int {
                TrueCount.value(runningCount: counter.runningCount, cardsRemaining: round.shoe.cardsRemaining)
            }
            if round.phase == .insurance {
                try round.resolveInsurance(taking: advisor.takesInsurance(trueCount: trueCount()) ? [0] : [])
            }
            while case .player(let spot, let hand) = round.phase {
                counter.count(round.revealedCards[seen...])
                seen = round.revealedCards.count
                let hands = round.spots[spot].hands
                let action = advisor.action(
                    for: hands[hand].hand, dealerUpCard: round.dealerUpCard.rank, handsOnSpot: hands.count,
                    trueCount: trueCount())
                #expect(round.allowedActions.contains(action))
                try round.perform(action)
            }
            counter.count(round.revealedCards[seen...])
            shoe = round.shoe
        }
    }
}
