import Testing

@testable import BlackjackCore

@Suite("Round: dealer play and settlement")
struct RoundTests {
    struct ExpectedHand: Decodable {
        let cards: [String]
        let outcome: Round.Outcome
        let net: Double
    }

    struct ExpectedSpot: Decodable {
        let net: Double
        let insuranceNet: Double?
        let hands: [ExpectedHand]
    }

    struct Expected: Decodable {
        let dealer: [String]
        let revealed: [String]?
        let spots: [ExpectedSpot]
    }

    struct Vector: Decodable, CustomTestStringConvertible {
        let name: String
        let rules: RuleSet
        let shoe: [String]
        let bets: [Double]
        let insurance: [Int]?
        let actions: [Round.Action]
        let expected: Expected
        var testDescription: String { name }
    }

    struct VectorFile: Decodable {
        let vectors: [Vector]
    }

    static let vectors = (try? loadVectors("rounds", as: VectorFile.self).vectors) ?? []

    private func ranks(_ cards: [Card]) -> [String] { cards.map(\.rank.code) }

    private func round(_ shoe: [String], rules: RuleSet = .standard, bets: [Double] = [1]) throws -> Round {
        try Round(rules: rules, shoe: Shoe(stacked: cards(shoe)), bets: bets)
    }

    @Test("The vector file loads")
    func vectorFileLoads() throws {
        #expect(try loadVectors("rounds", as: VectorFile.self).vectors.count >= 15)
    }

    @Test("Scripted rounds settle as the vectors say", arguments: vectors)
    func vector(_ vector: Vector) throws {
        var round = try Round(rules: vector.rules, shoe: Shoe(stacked: cards(vector.shoe)), bets: vector.bets)
        if let insurance = vector.insurance {
            try round.resolveInsurance(taking: Set(insurance))
        }
        for action in vector.actions {
            try round.perform(action)
        }
        #expect(round.phase == .finished)
        #expect(ranks(round.dealer.cards) == vector.expected.dealer)
        if let revealed = vector.expected.revealed {
            #expect(ranks(round.revealedCards) == revealed)
        }
        try #require(round.spots.count == vector.expected.spots.count)
        for (spot, expected) in zip(round.spots, vector.expected.spots) {
            #expect(spot.net == expected.net)
            #expect(spot.insuranceNet == expected.insuranceNet)
            try #require(spot.hands.count == expected.hands.count)
            for (hand, expectedHand) in zip(spot.hands, expected.hands) {
                #expect(ranks(hand.hand.cards) == expectedHand.cards)
                #expect(hand.outcome == expectedHand.outcome)
                #expect(hand.net == expectedHand.net)
            }
        }
        #expect(round.shoe.inPlay.isEmpty)
    }

    @Test("First two cards: hit, stand, double and surrender; no split without a pair")
    func firstActions() throws {
        var round = try round(["T", "7", "6", "8", "2", "4"])
        #expect(round.allowedActions == [.hit, .stand, .double, .surrender])
        try round.perform(.hit)
        #expect(round.allowedActions == [.hit, .stand])
        #expect(throws: Round.Error.notAllowed(.double)) {
            try round.perform(.double)
        }
        #expect(throws: Round.Error.notAllowed(.surrender)) {
            try round.perform(.surrender)
        }
    }

    @Test("Without late surrender there is no surrender")
    func noSurrender() throws {
        var rules = RuleSet.standard
        rules.surrender = .none
        let round = try round(["T", "7", "6", "8"], rules: rules)
        #expect(!round.allowedActions.contains(.surrender))
    }

    @Test("After a split: no surrender, and double only with double after split")
    func afterSplit() throws {
        var withDAS = try round(["8", "6", "8", "T", "3", "2"])
        #expect(withDAS.allowedActions.contains(.split))
        try withDAS.perform(.split)
        #expect(withDAS.phase == .player(spot: 0, hand: 0))
        #expect(withDAS.allowedActions == [.hit, .stand, .double])

        var rules = RuleSet.standard
        rules.doubleAfterSplit = false
        var withoutDAS = try round(["8", "6", "8", "T", "3", "2"], rules: rules)
        try withoutDAS.perform(.split)
        #expect(withoutDAS.allowedActions == [.hit, .stand])
        #expect(throws: Round.Error.notAllowed(.double)) {
            try withoutDAS.perform(.double)
        }
    }

    @Test("Splits stop at the most hands the rules allow")
    func splitLimit() throws {
        var round = try round(["8", "6", "8", "T", "8", "8", "8", "8", "8", "8"])
        try round.perform(.split)
        try round.perform(.split)
        try round.perform(.split)
        #expect(round.spots[0].hands.count == 4)
        #expect(!round.allowedActions.contains(.split))
    }

    @Test("Split aces stand after one card unless the rules allow more")
    func splitAces() throws {
        var round = try round(["A", "6", "A", "T", "A", "5", "9", "9", "T"])
        try round.perform(.split)
        // The first ace drew another ace, but resplitting aces is off: both hands stand.
        #expect(round.phase == .finished)

        var rules = RuleSet.standard
        rules.resplitAces = true
        var resplit = try Round(
            rules: rules, shoe: Shoe(stacked: cards(["A", "6", "A", "T", "A", "5", "9", "9", "T"])), bets: [1])
        try resplit.perform(.split)
        #expect(resplit.allowedActions == [.stand, .split])
        try resplit.perform(.split)
        #expect(resplit.spots[0].hands.count == 3)
    }

    @Test("Insurance is offered only with an ace up in a hole-card game")
    func insuranceOffer() throws {
        var aceUp = try round(["T", "A", "9", "7"])
        #expect(aceUp.phase == .insurance)
        #expect(aceUp.allowedActions.isEmpty)
        #expect(throws: Round.Error.noSuchSpot(3)) {
            try aceUp.resolveInsurance(taking: [3])
        }
        try aceUp.resolveInsurance()
        #expect(aceUp.phase == .player(spot: 0, hand: 0))

        var tenUp = try round(["T", "T", "9", "7"])
        #expect(tenUp.phase == .player(spot: 0, hand: 0))
        #expect(throws: Round.Error.notOfferingInsurance) {
            try tenUp.resolveInsurance()
        }
    }

    @Test("An empty shoe surfaces as an error")
    func emptyShoe() {
        #expect(throws: Round.Error.shoe(.empty)) {
            try round(["T", "6", "8"])
        }
    }

    @Test("Many seeded rounds with random play: every bet is settled exactly once")
    func simulation() throws {
        var generator = SeededGenerator(seed: 2026)
        var shoe = Shoe(decks: 6, generator: SeededGenerator(seed: 99))
        var rounds = 0
        while rounds < 20_000 {
            if shoe.needsShuffle { shoe.shuffle() }
            let spots = 1 + generator.uniform(below: 3)
            var round = try Round(rules: .standard, shoe: shoe, bets: Array(repeating: 1, count: spots))
            if round.phase == .insurance {
                let taking = Set((0..<spots).filter { _ in generator.uniform(below: 2) == 0 })
                try round.resolveInsurance(taking: taking)
            }
            while round.phase != .finished {
                let actions = round.allowedActions.sorted { $0.rawValue < $1.rawValue }
                try round.perform(actions[generator.uniform(below: actions.count)])
            }
            for spot in round.spots {
                #expect(spot.hands.allSatisfy { $0.outcome != nil && $0.net != nil && $0.isFinished })
                #expect((spot.insurance > 0) == (spot.insuranceNet != nil))
            }
            shoe = round.shoe
            #expect(shoe.totalCards == 312 && shoe.inPlay.isEmpty)
            rounds += 1
        }
    }

    @Test("Settling one hand: doubled, surrendered, blackjack at 3:2 and 6:5, push, loss")
    func settlementOfOneHand() {
        func hand(_ codes: [String]) -> Hand { Hand(cards(codes)) }
        let dealer18 = hand(["T", "8"])
        var doubled = hand(["6", "5"])
        doubled.double(with: cards(["9"])[0])
        #expect(Round.settlement(of: doubled, bet: 10, against: dealer18, blackjackPayout: .threeToTwo) == (.win, 20))
        var surrendered = hand(["T", "6"])
        surrendered.surrender()
        #expect(
            Round.settlement(of: surrendered, bet: 10, against: dealer18, blackjackPayout: .threeToTwo)
                == (.surrender, -5)
        )
        let blackjack = hand(["A", "K"])
        #expect(
            Round.settlement(of: blackjack, bet: 10, against: dealer18, blackjackPayout: .threeToTwo) == (
                .blackjack, 15
            ))
        #expect(
            Round.settlement(of: blackjack, bet: 10, against: dealer18, blackjackPayout: .sixToFive) == (.blackjack, 12)
        )
        #expect(
            Round.settlement(of: blackjack, bet: 10, against: hand(["A", "Q"]), blackjackPayout: .threeToTwo) == (
                .push, 0
            ))
        #expect(
            Round.settlement(of: hand(["T", "7"]), bet: 10, against: dealer18, blackjackPayout: .threeToTwo) == (
                .loss, -10
            ))
        #expect(
            Round.settlement(of: hand(["T", "8"]), bet: 10, against: dealer18, blackjackPayout: .threeToTwo) == (
                .push, 0
            ))
    }
}
