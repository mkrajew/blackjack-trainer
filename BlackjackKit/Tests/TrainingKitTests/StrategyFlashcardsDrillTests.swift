import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Strategy flashcards")
struct StrategyFlashcardsDrillTests {
    static let advisor = try! StrategyAdvisor(rules: .standard, countingSystem: nil)
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    func drill(
        _ selection: StrategyFlashcardsDrill.Selection = .progressive,
        book: MasteryBook = MasteryBook(),
        level: Int = 1,
        seed: UInt64 = 1
    ) -> StrategyFlashcardsDrill {
        StrategyFlashcardsDrill(
            advisor: Self.advisor,
            selection: selection,
            book: book,
            level: level,
            date: start,
            seed: seed
        )
    }

    func prompt(_ drill: inout StrategyFlashcardsDrill) -> DrillPrompt<StrategyFlashcardsDrill.Question>? {
        guard case .ask(let prompt) = drill.nextStep() else { return nil }
        return prompt
    }

    func book(mastering situations: [StrategySituation]) -> MasteryBook {
        var book = MasteryBook()
        for situation in situations {
            for _ in 0..<3 { book.record(situation.id, correct: true, at: start) }
        }
        return book
    }

    @Test("The ladder follows D18 C2")
    func ladder() {
        #expect(StrategyFlashcardsDrill.ladder.map(\.showsTotal) == [true, true, false, false, false])
        #expect(StrategyFlashcardsDrill.ladder.map(\.timeLimit) == [10, 7, 7, 5, 3].map { .seconds($0) })
        #expect(drill().levelCount == 5)
    }

    @Test("Every generated hand belongs to its situation and the right play is the advisor's, for all 330")
    func everySituation() {
        var generator = SeededGenerator(seed: 11)
        let chart = Self.advisor.chart
        let all = StrategySituation.all(in: chart)
        #expect(all.count == 330)
        for situation in all {
            for _ in 0..<12 {
                let cards = StrategyFlashcardsDrill.cards(for: situation.row, using: &generator)
                let hand = Hand(cards)
                #expect(cards.count == 2)
                switch situation.row {
                case .hard(let total):
                    #expect(!hand.isSoft && !hand.isPair && hand.total == total)
                case .soft(let total):
                    #expect(hand.isSoft && hand.total == total)
                case .pair(let rank):
                    #expect(hand.pairRank == rank)
                }
                let question = StrategyFlashcardsDrill.Question(
                    situation: situation,
                    cards: cards,
                    dealerUpCard: generator.card(situation.dealer),
                    showsTotal: true
                )
                #expect(question.dealerUpCard.rank == situation.dealer || situation.dealer == .ten)
                let advice = Self.advisor.advice(for: hand, dealerUpCard: question.dealerUpCard.rank)
                let evaluation = drill().evaluate(advice.action, to: question)
                #expect(evaluation.correct)
                #expect(evaluation.feedback.action == advice.action)
                #expect(evaluation.feedback.row == situation.row)
                #expect(evaluation.feedback.code == chart.code(situation.row, dealer: situation.dealer))
                let wrong = PlayerAction.allCases.first { $0 != advice.action }
                #expect(!drill().evaluate(wrong, to: question).correct)
                #expect(!drill().evaluate(nil, to: question).correct)
            }
        }
    }

    @Test("Ten-valued cards of every rank appear for tens")
    func tenValuedRanks() {
        var generator = SeededGenerator(seed: 2)
        let ranks = Set(
            (0..<200).flatMap { _ in StrategyFlashcardsDrill.cards(for: .pair(.ten), using: &generator) }.map(\.rank))
        #expect(ranks == [.ten, .jack, .queen, .king])
    }

    @Test("Categories join as the one before is 90 % mastered")
    func progressiveCategories() throws {
        let all = StrategySituation.all(in: Self.advisor.chart)
        func category(_ category: StrategySituation.Category) -> [StrategySituation] {
            all.filter { $0.category == category }
        }
        #expect(drill().activeCategories == [.hard])
        let hard = category(.hard)
        let almost = drill(book: book(mastering: Array(hard.prefix(131))))
        #expect(almost.activeCategories == [.hard])
        let enough = drill(book: book(mastering: Array(hard.prefix(132))))
        #expect(enough.activeCategories == [.hard, .soft])
        let pairsOpen = drill(book: book(mastering: hard + category(.soft)))
        #expect(pairsOpen.activeCategories == [.hard, .soft, .pairs])
        let everything = drill(book: book(mastering: all))
        #expect(everything.activeCategories == [.hard, .soft, .pairs, .surrender])

        var first = drill()
        for _ in 0..<40 {
            #expect(prompt(&first)?.question.situation.category == .hard)
        }
    }

    @Test("Chosen categories only; no categories, no questions")
    func chosenCategories() {
        var pairs = drill(.categories([.pairs, .surrender]))
        #expect(pairs.activeCategories == [.pairs, .surrender])
        for _ in 0..<30 {
            let category = prompt(&pairs)?.question.situation.category
            #expect(category == .pairs || category == .surrender)
        }
        var none = drill(.categories([]))
        #expect(none.nextStep() == nil)
    }

    @Test("Random selection covers its categories and never repeats a situation at once")
    func randomSelection() throws {
        var exam = drill(.random(Set(StrategySituation.Category.allCases)))
        let asked = (0..<400).compactMap { _ in prompt(&exam)?.question.situation }
        #expect(zip(asked, asked.dropFirst()).allSatisfy { $0 != $1 })
        #expect(Set(asked.map(\.category)) == Set(StrategySituation.Category.allCases))
        let lone = try StrategyAdvisor(rules: .standard, chart: testChart(["hard 16 vs T": "Rh"]))
        var single = StrategyFlashcardsDrill(advisor: lone, selection: .random([.surrender]), date: start, seed: 1)
        #expect(prompt(&single)?.item == "hard-16-vs-T")
        #expect(prompt(&single)?.item == "hard-16-vs-T")
    }

    @Test("The level sets the time limit and whether the total shows")
    func levels() {
        for (index, level) in StrategyFlashcardsDrill.ladder.enumerated() {
            var current = drill(level: index + 1)
            let step = prompt(&current)
            #expect(step?.timeLimit == TimeLimit(level.timeLimit))
            #expect(step?.question.showsTotal == level.showsTotal)
            #expect(step?.item == step?.question.situation.id)
        }
        #expect(drill(level: 9).currentLevel == StrategyFlashcardsDrill.ladder[4])
    }

    @Test("Answers update the mastery book; a missed situation comes back within five questions")
    func answersUpdateMastery() {
        var current = drill(seed: 5)
        let missed = prompt(&current)!.question
        current.answered(missed, correct: false, at: start)
        var later: [String] = []
        for _ in 0..<6 {
            let question = prompt(&current)!.question
            later.append(question.situation.id)
            current.answered(question, correct: true, at: start.addingTimeInterval(60))
        }
        #expect(later.prefix(6).contains(missed.situation.id))
        #expect(current.scheduler.book[missed.situation.id]?.box == 1)
    }

    @Test("A full session answered by the advisor scores every question, and a seed replays it")
    func session() async {
        func play(seed: UInt64) async -> SessionSummary? {
            let session = TrainingSession(
                drill: drill(seed: seed),
                adaptive: AdaptiveController(config: .standard(for: .strategyFlashcards), levels: 1...5),
                questionLimit: DrillKind.strategyFlashcards.questionsPerSession,
                clock: ManualClock().clock
            )
            return await runSession(session) { prompt in
                Self.advisor.action(for: prompt.question.hand, dealerUpCard: prompt.question.dealerUpCard.rank)
            }
        }
        let summary = await play(seed: 3)
        #expect(summary?.records.count == 20)
        #expect(summary?.accuracy == 1)
        #expect(summary?.endLevel == 2)
        #expect(await play(seed: 3)?.records.map(\.item) == summary?.records.map(\.item))
    }
}
