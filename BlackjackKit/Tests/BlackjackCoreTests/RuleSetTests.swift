import Foundation
import Testing

@testable import BlackjackCore

@Suite("Rule set")
struct RuleSetTests {
    @Test("The standard rules match D9")
    func standard() throws {
        let rules = RuleSet.standard
        #expect(rules.decks == 6)
        #expect(!rules.dealerHitsSoft17)
        #expect(rules.doubleAfterSplit)
        #expect(rules.doubleRule == .anyTwoCards)
        #expect(rules.surrender == .late)
        #expect(rules.blackjackPayout == .threeToTwo)
        #expect(rules.blackjackPayout.ratio == (3, 2))
        #expect(rules.holeCard == .peek)
        #expect(rules.penetration == 0.75)
        #expect(rules.strategyKey == "6D-S17-DAS-LS")
        try rules.validate()
    }

    @Test("The strategy key names the rules that change basic strategy")
    func strategyKey() {
        var rules = RuleSet.standard
        rules.dealerHitsSoft17 = true
        rules.surrender = .none
        #expect(rules.strategyKey == "6D-H17-DAS")
        rules.doubleAfterSplit = false
        rules.decks = 2
        #expect(rules.strategyKey == "2D-H17")
        rules.holeCard = .none
        #expect(rules.strategyKey == "2D-H17-ENHC")
        rules.blackjackPayout = .sixToFive
        rules.penetration = 0.5
        #expect(rules.strategyKey == "2D-H17-ENHC")
    }

    @Test("Doubling depends on the double rule and on double after split")
    func doubling() {
        var rules = RuleSet.standard
        #expect(rules.allowsDouble(on: Hand(cards(["A", "7"]))))
        #expect(rules.allowsDouble(on: Hand(cards(["T", "6"]))))
        #expect(!rules.allowsDouble(on: Hand(cards(["5", "4", "2"]))))
        #expect(rules.allowsDouble(on: Hand(cards(["5", "6"]), isFromSplit: true)))

        rules.doubleAfterSplit = false
        #expect(!rules.allowsDouble(on: Hand(cards(["5", "6"]), isFromSplit: true)))

        rules.doubleRule = .tenAndEleven
        #expect(rules.allowsDouble(on: Hand(cards(["6", "4"]))))
        #expect(!rules.allowsDouble(on: Hand(cards(["5", "4"]))))
        #expect(!rules.allowsDouble(on: Hand(cards(["A", "9"]))))

        rules.doubleRule = .nineToEleven
        #expect(rules.allowsDouble(on: Hand(cards(["5", "4"]))))
        #expect(!rules.allowsDouble(on: Hand(cards(["A", "8"]))))
    }

    @Test("A rule set survives a JSON round trip")
    func roundTrip() throws {
        var rules = RuleSet.standard
        rules.dealerHitsSoft17 = true
        rules.blackjackPayout = .sixToFive
        rules.holeCard = .none
        let data = try JSONEncoder().encode(rules)
        #expect(try JSONDecoder().decode(RuleSet.self, from: data) == rules)
    }

    @Test("Optional rules default to the standard ones when missing from JSON")
    func defaults() throws {
        let json = #"{ "decks": 6, "dealerHitsSoft17": false, "doubleAfterSplit": true, "surrender": "late" }"#
        #expect(try JSONDecoder().decode(RuleSet.self, from: Data(json.utf8)) == .standard)
    }

    @Test(
        "Values the engine does not support are rejected",
        arguments: [
            #"{ "decks": 0, "dealerHitsSoft17": false, "doubleAfterSplit": true, "surrender": "late" }"#,
            #"{ "decks": 6, "dealerHitsSoft17": false, "doubleAfterSplit": true, "surrender": "early" }"#,
            #"{ "decks": 6, "dealerHitsSoft17": false, "doubleAfterSplit": true, "surrender": "late", "maxHands": 9 }"#,
            #"{ "decks": 6, "dealerHitsSoft17": false, "doubleAfterSplit": true, "surrender": "none", "penetration": 0 }"#,
        ]
    )
    func invalid(json: String) {
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(RuleSet.self, from: Data(json.utf8))
        }
    }

    @Test("The dealer draws below 17 and on soft 17 only when the rules say so")
    func dealerDraws() {
        var h17 = RuleSet.standard
        h17.dealerHitsSoft17 = true
        let hands = [
            ["T", "6"], ["T", "7"], ["A", "6"], ["A", "7"], ["5", "A", "A"], ["4", "A", "A"], ["T", "6", "5"],
        ].map {
            Hand(cards($0))
        }
        #expect(hands.map(RuleSet.standard.dealerHits) == [true, false, false, false, false, true, false])
        #expect(hands.map(h17.dealerHits) == [true, false, true, false, true, true, false])
    }
}
