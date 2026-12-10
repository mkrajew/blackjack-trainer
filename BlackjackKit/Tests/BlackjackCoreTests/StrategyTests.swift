import Foundation
import Testing

@testable import BlackjackCore

@Suite("Strategy chart and advisor")
struct StrategyTests {
    struct Vector: Decodable, CustomTestStringConvertible {
        let rules: String
        let hand: [String]
        let dealer: Rank
        let fromSplit: Bool?
        let handsOnSpot: Int?
        let row: String
        let expected: String
        var testDescription: String {
            "\(hand.joined(separator: ",")) vs \(dealer)\(fromSplit == true ? " split" : "")"
                + (handsOnSpot.map { " (\($0) hands)" } ?? "")
        }
    }

    struct VectorFile: Decodable {
        let vectors: [Vector]
    }

    static let vectors = (try? loadVectors("strategy-6D-S17-DAS-LS", as: VectorFile.self).vectors) ?? []
    static let letters: [PlayerAction: String] = [.hit: "H", .stand: "S", .double: "D", .split: "P", .surrender: "R"]

    private func rowName(_ row: StrategyChart.Row) -> String {
        switch row {
        case .hard(let total): "hard \(total)"
        case .soft(let total): "soft \(total)"
        case .pair(let rank): "pair \(rank.code)"
        }
    }

    @Test("The shipped chart names its reference and covers the standard rules")
    func shippedChart() throws {
        let chart = try StrategyChart.builtIn(for: .standard)
        #expect(chart.id == "4to8D-S17")
        #expect(chart.reference.url == "https://wizardofodds.com/games/blackjack/strategy/4-decks/")
        #expect(chart.rules.contains("6D-S17-DAS-LS"))
        #expect(chart.rules.contains("8D-S17"))
        #expect(StrategyChart.allRows.count == 38)
        var h17 = RuleSet.standard
        h17.dealerHitsSoft17 = true
        #expect(throws: StrategyChart.LoadError.noChart(forRules: "6D-H17-DAS-LS")) {
            try StrategyChart.builtIn(for: h17)
        }
    }

    @Test("The vector file loads and reaches every chart cell")
    func vectorFileLoads() throws {
        let vectors = try loadVectors("strategy-6D-S17-DAS-LS", as: VectorFile.self).vectors
        #expect(vectors.count == Self.vectors.count)
        let cells = Set(vectors.map { "\($0.row) vs \($0.dealer.code)" })
        #expect(cells.count == StrategyChart.allRows.count * StrategyChart.dealerColumns.count)
    }

    @Test("The advisor plays every vector as the reference's text says", arguments: vectors)
    func vector(_ vector: Vector) throws {
        let rules = RuleSet.standard
        try #require(vector.rules == rules.strategyKey)
        let advisor = try StrategyAdvisor(rules: rules)
        let hand = Hand(cards(vector.hand), isFromSplit: vector.fromSplit ?? false)
        let advice = advisor.advice(for: hand, dealerUpCard: vector.dealer, handsOnSpot: vector.handsOnSpot ?? 1)
        #expect(Self.letters[advice.action] == vector.expected)
        #expect(rowName(advice.row) == vector.row)
    }

    @Test("Kings, queens and jacks use the ten column and split as tens")
    func faceCards() throws {
        let advisor = try StrategyAdvisor()
        #expect(advisor.action(for: Hand(cards(["T", "6"])), dealerUpCard: .king) == .surrender)
        #expect(advisor.action(for: Hand(cards(["K", "Q"])), dealerUpCard: .six) == .stand)
        #expect(advisor.advice(for: Hand(cards(["K", "Q"])), dealerUpCard: .six).row == .pair(.ten))
    }

    @Test("Compound codes fall back when the rules do not allow the first choice")
    func compoundFallbacks() throws {
        let chart = try StrategyChart.builtIn(for: .standard)
        var rules = RuleSet.standard
        rules.doubleAfterSplit = false
        rules.surrender = .none
        let advisor = StrategyAdvisor(rules: rules, chart: chart)
        // Ph without double after split: hit.
        #expect(advisor.advice(for: Hand(cards(["2", "2"])), dealerUpCard: .two).code == .splitIfDAS)
        #expect(advisor.action(for: Hand(cards(["2", "2"])), dealerUpCard: .two) == .hit)
        #expect(advisor.action(for: Hand(cards(["6", "6"])), dealerUpCard: .two) == .hit)
        #expect(advisor.action(for: Hand(cards(["2", "2"])), dealerUpCard: .four) == .split)
        // Rh without surrender: hit.
        #expect(advisor.action(for: Hand(cards(["T", "6"])), dealerUpCard: .ten) == .hit)
        // Dh and Ds without a double after a split.
        #expect(advisor.action(for: Hand(cards(["6", "5"]), isFromSplit: true), dealerUpCard: .six) == .hit)
        #expect(advisor.action(for: Hand(cards(["A", "7"]), isFromSplit: true), dealerUpCard: .four) == .stand)
    }

    @Test("Split aces that may not draw stand, whatever the chart says")
    func splitAcesStand() throws {
        let advisor = try StrategyAdvisor()
        let hand = Hand(cards(["A", "5"]), isFromSplit: true)
        #expect(advisor.advice(for: hand, dealerUpCard: .six).code == .doubleOrHit)
        #expect(advisor.action(for: hand, dealerUpCard: .six) == .stand)
    }

    @Test(
        "Malformed charts are rejected",
        arguments: [
            ("missing row", #"{ "4": ["H","H","H","H","H","H","H","H","H","H"] }"#, "pairs"),
            ("short row", #"{ "2": ["P"] }"#, "pairs"),
            ("unknown code", #"{ "2": ["X","H","H","H","H","H","H","H","H","H"] }"#, "pairs"),
        ]
    )
    func malformed(name: String, replacement: String, key: String) throws {
        var chart = try validChartJSON()
        chart[key] = try JSONSerialization.jsonObject(with: Data(replacement.utf8))
        let data = try JSONSerialization.data(withJSONObject: chart)
        #expect(throws: DecodingError.self) {
            try StrategyChart(jsonData: data)
        }
    }

    @Test("Wrong dealer columns are rejected")
    func wrongColumns() throws {
        var chart = try validChartJSON()
        chart["dealer"] = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "T"]
        let data = try JSONSerialization.data(withJSONObject: chart)
        #expect(throws: DecodingError.self) {
            try StrategyChart(jsonData: data)
        }
    }

    @Test("Basic strategy only ever picks an allowed action in real rounds")
    func playsRounds() throws {
        let advisor = try StrategyAdvisor()
        var shoe = Shoe(decks: 6, generator: SeededGenerator(seed: 17))
        for _ in 0..<5_000 {
            if shoe.needsShuffle { shoe.shuffle() }
            var round = try Round(rules: .standard, shoe: shoe, bets: [1, 1])
            if round.phase == .insurance { try round.resolveInsurance() }
            while case .player(let spot, let hand) = round.phase {
                let hands = round.spots[spot].hands
                let action = advisor.action(
                    for: hands[hand].hand, dealerUpCard: round.dealerUpCard.rank, handsOnSpot: hands.count)
                #expect(round.allowedActions.contains(action))
                try round.perform(action)
            }
            shoe = round.shoe
        }
    }

    private func validChartJSON() throws -> [String: Any] {
        let url = try #require(
            ResourceBundle.bundle.url(
                forResource: "4to8D-S17", withExtension: "json", subdirectory: "Resources/Strategy"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }
}
