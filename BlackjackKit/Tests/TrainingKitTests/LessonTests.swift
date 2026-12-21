import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Lessons")
struct LessonTests {
    private let library: LessonLibrary

    init() throws {
        library = try LessonLibrary.builtIn()
    }

    @Test("The introduction keeps the rulebook lessons, chapter 1 the chart, chapters 2 and 3 two each")
    func builtIn() throws {
        #expect(
            library.lessons(inChapter: "the-game").map(\.id) == ["rules-of-the-game", "your-moves"])
        #expect(library.lessons(inChapter: "basic-strategy").map(\.id) == ["strategy-chart"])
        #expect(library.lessons(inChapter: "running-count").map(\.id) == ["hi-lo-values", "running-count"])
        #expect(
            library.lessons(inChapter: "true-count-and-betting").map(\.id)
                == ["true-count", "when-counting-makes-sense"])
        let curriculum = try Curriculum.builtIn()
        for lesson in library.lessons {
            #expect(curriculum.chapter(lesson.chapter)?.isAvailable == true, "\(lesson.id)")
        }
    }

    @Test("Every demo is used by a lesson")
    func demos() {
        let used = library.lessons.flatMap(\.cards).flatMap(\.blocks).compactMap { block in
            if case .interactive(let demo) = block { demo } else { nil }
        }
        #expect(Set(used) == Set(LessonDemo.allCases))
    }

    @Test("Every text key has English text in the app's String Catalog")
    func stringCatalog() throws {
        let catalog = URL(filePath: #filePath)
            .appending(path: "../../../../App/BlackjackTrainer/Localizable.xcstrings").standardized
        struct Catalog: Decodable {
            struct Entry: Decodable {
                struct Localization: Decodable {
                    struct Unit: Decodable { var value: String }
                    var stringUnit: Unit?
                }
                var localizations: [String: Localization]?
            }
            var strings: [String: Entry]
        }
        let strings = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: catalog)).strings
        let keys = library.lessons.flatMap(\.localizationKeys)
        for key in keys {
            let value = strings[key]?.localizations?["en"]?.stringUnit?.value
            #expect(value?.isEmpty == false, "Missing English text for \(key)")
        }
        let unused = Set(strings.keys.filter { $0.hasPrefix("lesson.") }).subtracting(keys)
        #expect(unused.isEmpty, "Keys no lesson uses: \(unused.sorted())")
    }

    // MARK: - What the lessons claim (D16)

    /// The strategy lesson's sentences and cheat sheet, checked against the chart of the standard table.
    @Test("Strategy statements match the chart")
    func strategyClaims() throws {
        let chart = try StrategyChart.builtIn(for: .standard)
        let weak: [Rank] = [.two, .three, .four, .five, .six]
        func expect(_ row: StrategyChart.Row, _ dealers: [Rank], _ codes: Set<StrategyChart.Code>) {
            for dealer in dealers {
                let code = chart.code(row, dealer: dealer)
                #expect(codes.contains(code), "\(row) against \(dealer): \(code.rawValue)")
            }
        }
        let all = StrategyChart.dealerColumns
        func others(than dealers: [Rank]) -> [Rank] { all.filter { !dealers.contains($0) } }

        // Hard hands.
        for total in 17...21 { expect(.hard(total), all, [.stand]) }
        for total in 4...8 { expect(.hard(total), all, [.hit]) }
        for total in 13...16 {
            expect(.hard(total), weak, [.stand])
            expect(.hard(total), others(than: weak), [.hit, .surrenderOrHit])
        }
        expect(.hard(12), [.four, .five, .six], [.stand])
        expect(.hard(12), others(than: [.four, .five, .six]), [.hit])
        expect(.hard(11), others(than: [.ace]), [.doubleOrHit])
        expect(.hard(11), [.ace], [.hit])
        expect(.hard(10), others(than: [.ten, .ace]), [.doubleOrHit])
        expect(.hard(10), [.ten, .ace], [.hit])

        // Soft hands.
        for total in 19...21 { expect(.soft(total), all, [.stand]) }

        // Pairs.
        expect(.pair(.ace), all, [.split])
        expect(.pair(.eight), all, [.split])
        expect(.pair(.ten), all, [.stand])
        for dealer in all {
            #expect(chart.code(.pair(.five), dealer: dealer) == chart.code(.hard(10), dealer: dealer))
        }

        // Surrender: exactly 16 against 9, ten or ace and 15 against ten.
        let surrenders = StrategyChart.allRows.flatMap { row in
            all.filter { chart.code(row, dealer: $0) == .surrenderOrHit }.map { "\(row) \($0)" }
        }
        let expected: [(Int, Rank)] = [(15, .ten), (16, .nine), (16, .ten), (16, .ace)]
        #expect(surrenders == expected.map { "\(StrategyChart.Row.hard($0.0)) \($0.1)" })
    }

    @Test("Never take insurance")
    func insurance() throws {
        #expect(try StrategyAdvisor().takesInsurance(trueCount: nil) == false)
    }

    @Test("The check questions' answers are what the engine says")
    func questions() throws {
        let advisor = try StrategyAdvisor()
        #expect(!RuleSet.standard.dealerHits(hand("Ad 6s")))
        #expect(
            Round.settlement(of: hand("As Kh"), bet: 10, against: hand("Th 9c"), blackjackPayout: .threeToTwo).net
                == 15)
        #expect(advisor.action(for: hand("Th 6c"), dealerUpCard: .six) == .stand)
        #expect(advisor.action(for: hand("8h 8c"), dealerUpCard: .ten) == .split)
        #expect(runningCount("5h") == 1)
        #expect(runningCount("8s Ad") == -1)
        #expect(runningCount("4s Qh 6d 2c 8s") == 2)
    }

    @Test("The deviations lesson's indexes are the engine's (D16)")
    func deviationClaims() throws {
        let advisor = try StrategyAdvisor()
        func play(_ cards: String, _ dealer: Rank, _ trueCount: Int?) -> PlayerAction {
            advisor.action(for: hand(cards), dealerUpCard: dealer, trueCount: trueCount)
        }
        #expect(play("7h 4c 5d", .ten, 0) == .stand && play("7h 4c 5d", .ten, -1) == .hit)
        #expect(advisor.takesInsurance(trueCount: 3) && !advisor.takesInsurance(trueCount: 2))
        #expect(play("7h 5c", .three, nil) == .hit)
        #expect(play("7h 5c", .three, 2) == .stand && play("7h 5c", .three, 1) == .hit)
        #expect(play("8s 5h", .two, nil) == .stand)
        #expect(play("8s 5h", .two, -1) == .stand && play("8s 5h", .two, -2) == .hit)
        #expect(play("8s 6h", .ten, 3) == .surrender && play("8s 6h", .ten, 2) != .surrender)
        #expect(play("7h 4c 4d", .ten, 4) == .stand && play("7h 4c 4d", .ten, 3) == .hit)
    }

    @Test("The soft and hard examples are what the engine says")
    func softAndHardClaims() {
        #expect(hand("Ad 6s").isSoft && hand("Ad 6s").total == 17)
        #expect(!hand("Ad 6s Th").isSoft && hand("Ad 6s Th").total == 17)
    }

    @Test("The moves lesson's examples are what the engine says")
    func moveClaims() {
        #expect(hand("Th 2c").total == 12)
        #expect(hand("Th 2c 7d").total == 19)
        #expect(hand("6h 5c").total == 11)
        #expect(hand("8h 8c").isPair && hand("8h 8c").total == 16)
        #expect(hand("8h 3d").total == 11)
        #expect(!RuleSet.standard.hitSplitAces)
        var doubled = hand("6h 5c")
        doubled.double(with: Card(.two, .diamonds))
        #expect(
            Round.settlement(of: doubled, bet: 10, against: hand("Th 9c"), blackjackPayout: .threeToTwo).net == -20)
        var surrendered = hand("Th 6c")
        surrendered.surrender()
        #expect(
            Round.settlement(of: surrendered, bet: 10, against: hand("Th 9c"), blackjackPayout: .threeToTwo).net
                == -5)
    }

    @Test("The counts in the Hi-Lo lessons are what the engine says")
    func countClaims() {
        for card in cards("2s 4h 6d") { #expect(CountingSystem.hiLo.tag(for: card.rank) == 1) }
        for card in cards("Tc Qs Ah") { #expect(CountingSystem.hiLo.tag(for: card.rank) == -1) }
        #expect(runningCount("5c Kd") == 0)
        #expect(runningCount("5s Kh 3d 9c 2h") == 2)
        #expect(runningCount("6h Js 3c") == 1)
        var deck = Counter(system: .hiLo, decks: 1)
        deck.count(Card.deck)
        #expect(deck.runningCount == 0)
    }

    @Test("The true count lesson's numbers are what the engine says (floored, D16)")
    func trueCountClaims() {
        #expect(TrueCount.value(runningCount: 6, decksRemaining: 3) == 2)
        #expect(TrueCount.value(runningCount: 6, decksRemaining: 1.5) == 4)
        #expect(TrueCount.value(runningCount: 6, decksRemaining: 1) == 6)
        #expect(TrueCount.value(runningCount: 6, decksRemaining: 6) == 1)
        #expect(TrueCount.value(runningCount: -2, decksRemaining: 4) == -1)
        #expect(TrueCount.value(runningCount: 2.8, decksRemaining: 1) == 2)
        #expect(BetRamp.standard.units(for: 3) == 4)
        #expect(BetRamp.standard.units == [1, 2, 4, 6, 8])
        #expect(RuleSet.standard.decks == 6)
        #expect(RuleSet.standard.penetration == 0.75)
    }

    @Test("Shoe versus machine: real rounds; the shoe's true count climbs to +3 and more, the machine's stays at 0")
    func shoeVersusMachine() throws {
        let simulation = CountingSimulation(advisor: try StrategyAdvisor())
        for seed in UInt64(1)...5 {
            let shoe = simulation.trueCounts(mode: .cutCard(penetration: 0.75), rounds: 100, seed: seed)
            let machine = simulation.trueCounts(mode: .continuousShuffle, rounds: 100, seed: seed)
            #expect(shoe.count == 100 && machine.count == 100)
            #expect(machine.allSatisfy { $0 == 0 })
            #expect(Set(shoe).count > 3)
            #expect(simulation.trueCounts(mode: .cutCard(penetration: 0.75), rounds: 100, seed: seed) == shoe)
        }
        let many = simulation.trueCounts(mode: .cutCard(penetration: 0.75), rounds: 2000, seed: 9)
        #expect(many.contains { $0 >= 3 })
        #expect(many.contains { $0 <= -3 })
    }

    @Test("Penetration: a deeper cut card gives more rounds at a true count of +2 or more")
    func penetration() throws {
        let simulation = CountingSimulation(advisor: try StrategyAdvisor())
        let shallow = simulation.share(atLeast: 2, penetration: 0.5, rounds: 3000, seed: 4)
        let deep = simulation.share(atLeast: 2, penetration: 0.85, rounds: 3000, seed: 4)
        #expect(shallow > 0)
        #expect(deep > shallow * 1.5, "\(shallow) → \(deep)")
    }

    private func cards(_ codes: String) -> [Card] {
        codes.split(separator: " ").map { Card(code: String($0))! }
    }

    private func hand(_ codes: String) -> Hand {
        Hand(cards(codes))
    }

    private func runningCount(_ codes: String) -> Double {
        var counter = Counter(system: .hiLo, decks: 6)
        counter.count(cards(codes))
        return counter.runningCount
    }

    // MARK: - Validation

    private static let text = #"{ "type": "text", "text": "a" }"#
    private static let summary = #"{ "type": "summary", "points": ["a"] }"#

    /// Five cards, the first with `blocks`, the last a summary.
    private func load(first blocks: String, last: String = summary) throws -> LessonLibrary {
        let all = [blocks, Self.text, Self.text, Self.text, last]
        let cards = all.enumerated().map { index, blocks in
            #"{ "id": "c\#(index)", "title": "t", "blocks": [\#(blocks)] }"#
        }
        let json = #"""
            { "lessons": [ { "id": "l", "chapter": "basic-strategy", "title": "t",
              "cards": [\#(cards.joined(separator: ","))] } ] }
            """#
        return try LessonLibrary(jsonData: Data(json.utf8))
    }

    @Test("A minimal lesson loads")
    func minimal() throws {
        #expect(try load(first: Self.text).lessons.count == 1)
    }

    @Test(
        "Unknown block types, images, demos, animations, chart rows and cards are rejected",
        arguments: [
            #"{ "type": "video" }"#,
            #"{ "type": "image", "image": "photo" }"#,
            #"{ "type": "interactive", "demo": "roulette" }"#,
            #"{ "type": "animation", "animation": "spin", "cards": ["As"] }"#,
            #"{ "type": "image", "image": "strategyChart", "rows": ["hard:30"] }"#,
            #"{ "type": "image", "image": "cards", "cards": ["1x"] }"#,
        ])
    func unknown(block: String) {
        #expect(throws: DecodingError.self) { try load(first: block) }
    }

    @Test("A card without content is rejected")
    func emptyCard() {
        #expect(throws: LessonLibrary.ValidationError.emptyCard(lesson: "l", card: "c0")) { try load(first: "") }
    }

    @Test(
        "A block with nothing to show is rejected",
        arguments: [
            #"{ "type": "text", "text": "" }"#,
            #"{ "type": "image", "image": "cards", "cards": [] }"#,
            #"{ "type": "image", "image": "strategyChart", "rows": [] }"#,
            #"{ "type": "animation", "animation": "deal", "cards": [] }"#,
        ])
    func emptyBlock(block: String) {
        #expect(throws: LessonLibrary.ValidationError.emptyBlock(lesson: "l", card: "c0")) {
            try load(first: block)
        }
    }

    @Test(
        "A question needs two answers and a right one among them",
        arguments: [
            #"{ "type": "question", "prompt": "p", "options": ["a"], "answer": 0, "explanation": "e" }"#,
            #"{ "type": "question", "prompt": "p", "options": ["a", "b"], "answer": 2, "explanation": "e" }"#,
        ])
    func invalidQuestion(block: String) {
        #expect(throws: LessonLibrary.ValidationError.invalidQuestion(lesson: "l", card: "c0")) {
            try load(first: block)
        }
    }

    @Test("The summary is the last card")
    func summaryPlace() {
        #expect(throws: LessonLibrary.ValidationError.summaryNotLast(lesson: "l")) {
            try load(first: Self.summary)
        }
        #expect(throws: LessonLibrary.ValidationError.summaryNotLast(lesson: "l")) {
            try load(first: Self.text, last: Self.text)
        }
    }

    // MARK: - Seen lessons

    @Test("Progress stored before lessons existed still loads")
    func oldProgress() throws {
        let old = LearnerProgress(highestLevels: [.rulesQuiz: 3], passedExams: ["basic-strategy": .distantPast])
        var object = try #require(
            try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as? [String: Any])
        object["seenLessons"] = nil
        let decoded = try JSONDecoder().decode(
            LearnerProgress.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(decoded == old)
    }

    @Test("Seen lessons are stored")
    func seenLessons() throws {
        let progress = LearnerProgress(seenLessons: ["hi-lo-values"])
        let decoded = try JSONDecoder().decode(LearnerProgress.self, from: JSONEncoder().encode(progress))
        #expect(decoded.seenLessons == ["hi-lo-values"])
    }
}
