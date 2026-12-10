import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Library")
struct LibraryTests {
    private let glossary: Glossary

    init() throws {
        glossary = try Glossary.builtIn()
    }

    @Test("Every glossary key has English text in the app's String Catalog")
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
        let keys = glossary.terms.flatMap { [$0.term, $0.definition] }
        for key in keys {
            let value = strings[key]?.localizations?["en"]?.stringUnit?.value
            #expect(value?.isEmpty == false, "Missing English text for \(key)")
        }
        let unused = Set(strings.keys.filter { $0.hasPrefix("glossary.") }).subtracting(keys)
        #expect(unused.isEmpty, "Keys no term uses: \(unused.sorted())")
    }

    @Test("Empty, repeated and misnamed entries are rejected")
    func validation() {
        func entry(_ id: String, term: String? = nil) -> String {
            #"{ "id": "\#(id)", "term": "\#(term ?? "glossary.\(id).term")", "definition": "glossary.\#(id).definition" }"#
        }
        func load(_ entries: [String]) throws -> Glossary {
            try Glossary(jsonData: Data(#"{ "terms": [\#(entries.joined(separator: ","))] }"#.utf8))
        }
        #expect(throws: Glossary.ValidationError.empty) { try load([]) }
        #expect(throws: Glossary.ValidationError.duplicateID("a")) { try load([entry("a"), entry("a")]) }
        #expect(throws: Glossary.ValidationError.unexpectedKey("b")) { try load([entry("a", term: "b")]) }
    }

    /// The definitions that say what the engine does (D4, D16).
    @Test("The glossary's claims are what the engine says")
    func claims() throws {
        // Hi-Lo: 2–6 count +1, 7–9 count 0, tens, face cards and aces −1.
        for rank in Rank.allCases {
            let expected: Double =
                rank == .ace || rank.isTenValued ? -1 : [.seven, .eight, .nine].contains(rank) ? 0 : 1
            #expect(CountingSystem.hiLo.tag(for: rank) == expected, "\(rank)")
        }
        // Basic strategy never takes insurance.
        #expect(try StrategyAdvisor().takesInsurance(trueCount: nil) == false)
        // A 21 after splitting is not blackjack.
        let cards = [Card(.ace, .spades), Card(.king, .hearts)]
        #expect(Hand(cards).isBlackjack)
        #expect(!Hand(cards, isFromSplit: true).isBlackjack)
    }

    @Test("The chart sections cover every flashcard situation once")
    func sections() throws {
        let chart = try StrategyChart.builtIn(for: .standard)
        let rows = StrategyChartSection.allCases.flatMap(\.rows)
        #expect(Set(rows) == Set(StrategySituation.all(in: chart).map(\.row)))
        #expect(rows.count == Set(rows).count)
    }

    @Test("A looked-up cell reads its own row and gives the advisor's play")
    func lookup() throws {
        var bare = RuleSet.standard
        bare.surrender = .none
        bare.doubleAfterSplit = false
        for rules in [RuleSet.standard, bare] {
            let advisor = try StrategyAdvisor(rules: rules)
            for row in StrategyChartSection.allCases.flatMap(\.rows) {
                for dealer in StrategyChart.dealerColumns {
                    let cell = StrategyChartLookup(advisor: advisor, row: row, dealer: dealer)
                    let advice = advisor.advice(for: Hand(cell.cards), dealerUpCard: dealer)
                    #expect(advice.row == row)
                    #expect(cell.code == advisor.chart.code(row, dealer: dealer))
                    #expect(cell.action == advice.action)
                }
            }
        }
    }

    @Test("Without surrender or double after split the table's play is the code's fallback")
    func fallback() throws {
        var bare = RuleSet.standard
        bare.surrender = .none
        bare.doubleAfterSplit = false
        let standard = try StrategyAdvisor()
        let advisor = try StrategyAdvisor(rules: bare)

        let sixteen = StrategyChartLookup(advisor: advisor, row: .hard(16), dealer: .ten)
        #expect(sixteen.action == .hit && sixteen.isFallback)
        #expect(!StrategyChartLookup(advisor: standard, row: .hard(16), dealer: .ten).isFallback)

        let twos = StrategyChartLookup(advisor: advisor, row: .pair(.two), dealer: .two)
        #expect(twos.action == .hit && twos.isFallback)
        #expect(StrategyChartLookup(advisor: standard, row: .pair(.two), dealer: .two).action == .split)
    }
}
