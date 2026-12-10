import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Strategy situations")
struct StrategySituationTests {
    @Test("The shipped chart gives 330 situations: 146 hard, 80 soft, 100 pairs, 4 surrender")
    func shippedChart() throws {
        let chart = try StrategyChart.builtIn(for: .standard)
        let situations = StrategySituation.all(in: chart)
        #expect(situations.count == 330)
        #expect(Set(situations.map(\.id)).count == 330)
        let counts = Dictionary(grouping: situations, by: \.category).mapValues(\.count)
        #expect(counts == [.hard: 146, .soft: 80, .pairs: 100, .surrender: 4])
        #expect(
            situations.filter { $0.category == .surrender }.map(\.id)
                == ["hard-15-vs-T", "hard-16-vs-9", "hard-16-vs-T", "hard-16-vs-A"]
        )
        #expect(situations.first?.id == "hard-5-vs-2")
        #expect(situations.last?.id == "pair-A-vs-A")
        #expect(situations.contains { $0.id == "soft-18-vs-9" && $0.category == .soft })
        #expect(situations.contains { $0.id == "pair-T-vs-6" && $0.category == .pairs })
    }

    @Test("Each situation is a two-card decision of its row, and its category follows its chart cell")
    func derivedFromChart() throws {
        let chart = try StrategyChart.builtIn(for: .standard)
        for situation in StrategySituation.all(in: chart) {
            switch situation.row {
            case .hard(let total): #expect(StrategySituation.hardTotals.contains(total))
            case .soft(let total): #expect(StrategySituation.softTotals.contains(total))
            case .pair: break
            }
            #expect(StrategyChart.dealerColumns.contains(situation.dealer))
            let surrender: Set<StrategyChart.Code> = [.surrenderOrHit, .surrenderOrStand, .surrenderOrSplit]
            #expect(
                surrender.contains(chart.code(situation.row, dealer: situation.dealer))
                    == (situation.category == .surrender))
        }
    }

    @Test("Surrender cells in soft and pair rows go to surrender too")
    func surrenderInOtherRows() throws {
        func row(_ code: String) -> [String] { Array(repeating: code, count: 10) }
        var soft18 = row("S")
        soft18[8] = "Rs"
        var pair8 = row("P")
        pair8[9] = "Rp"
        let chart: [String: Any] = [
            "id": "test",
            "name": "Test chart",
            "rules": ["test"],
            "reference": ["source": "Test"],
            "dealer": ["2", "3", "4", "5", "6", "7", "8", "9", "T", "A"],
            "hard": Dictionary(uniqueKeysWithValues: (4...21).map { ("\($0)", row("H")) }),
            "soft": Dictionary(uniqueKeysWithValues: (12...21).map { ("\($0)", $0 == 18 ? soft18 : row("S")) }),
            "pairs": Dictionary(
                uniqueKeysWithValues: ["2", "3", "4", "5", "6", "7", "8", "9", "T", "A"].map {
                    ($0, $0 == "8" ? pair8 : row("P"))
                }),
        ]
        let situations = StrategySituation.all(
            in: try StrategyChart(jsonData: JSONSerialization.data(withJSONObject: chart)))
        #expect(situations.count == 330)
        #expect(situations.filter { $0.category == .surrender }.map(\.id) == ["soft-18-vs-T", "pair-8-vs-A"])
    }
}

@Suite("Mastery book")
struct MasteryBookTests {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let day: TimeInterval = 86_400

    @Test("Standard spacing follows D18 B1, B2 and B5")
    func standardConfig() {
        let config = MasteryConfig.standard
        #expect(config.maxBox == 5)
        #expect(config.masteredBox == 3)
        #expect(config.retryGap == 3...5)
        #expect((0...5).map { config.interval(forBox: $0) / day } == [0, 1, 2, 4, 8, 16])
    }

    @Test("Right answers move an item up a box each, up to box 5; a miss puts it back in box 0")
    func boxes() {
        var book = MasteryBook()
        #expect(book["x"] == nil)
        var date = start
        for expectedBox in [1, 2, 3, 4, 5, 5] {
            book.record("x", correct: true, at: date)
            #expect(book["x"]?.box == expectedBox)
            #expect(book["x"]?.due == date.addingTimeInterval(MasteryConfig.standard.interval(forBox: expectedBox)))
            #expect(book["x"]?.lastAnswered == date)
            date = date.addingTimeInterval(60)
        }
        book.record("x", correct: false, at: date)
        #expect(book["x"] == MasteryRecord(box: 0, lastAnswered: date, due: date, answers: 7, correctAnswers: 6))
    }

    @Test("Mastered from box 3; counts and shares over a list of items")
    func mastered() {
        var book = MasteryBook()
        for _ in 0..<3 { book.record("a", correct: true, at: start) }
        for _ in 0..<2 { book.record("b", correct: true, at: start) }
        #expect(book.isMastered("a"))
        #expect(!book.isMastered("b"))
        #expect(!book.isMastered("new"))
        #expect(book.masteredCount(of: ["a", "b", "new"]) == 1)
        #expect(book.masteredShare(of: ["a", "b", "c", "d"]) == 0.25)
        #expect(book.masteredShare(of: []) == 0)
        let strict = MasteryConfig(intervalDays: [1, 2, 4, 8, 16], masteredBox: 4, retryGap: 3...5)
        #expect(!book.isMastered("a", config: strict))
    }

    @Test("An item is due from its due date; a new item is not due")
    func due() {
        var book = MasteryBook()
        book.record("a", correct: true, at: start)
        #expect(!book.isDue("a", at: start.addingTimeInterval(day - 1)))
        #expect(book.isDue("a", at: start.addingTimeInterval(day)))
        #expect(!book.isDue("new", at: start))
    }

    @Test("A session's records apply in order, and the book round-trips through JSON")
    func applyRecords() throws {
        var book = MasteryBook()
        let records = [true, true, false, true].enumerated().map { index, correct in
            AnswerRecord(
                drill: .strategyFlashcards,
                item: "hard-16-vs-T",
                correct: correct,
                responseTime: .seconds(2),
                level: 1,
                date: start.addingTimeInterval(Double(index))
            )
        }
        book.record(records)
        #expect(book["hard-16-vs-T"]?.box == 1)
        #expect(book["hard-16-vs-T"]?.answers == 4)
        #expect(book["hard-16-vs-T"]?.correctAnswers == 3)
        #expect(book.records.count == 1)
        let decoded = try JSONDecoder().decode(MasteryBook.self, from: JSONEncoder().encode(book))
        #expect(decoded == book)
        #expect(
            try JSONDecoder().decode(MasteryConfig.self, from: JSONEncoder().encode(MasteryConfig.standard))
                == .standard)
    }
}

@Suite("Review scheduler")
struct ReviewSchedulerTests {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let day: TimeInterval = 86_400
    let items = (1...10).map { "item-\($0)" }

    /// Asks `count` questions, answering right unless the item is in `wrong`; returns the items asked.
    func run(
        _ scheduler: inout ReviewScheduler,
        _ count: Int,
        from candidates: [String],
        wrong: Set<String> = [],
        at date: Date
    ) -> [String] {
        (0..<count).compactMap { _ in
            guard let item = scheduler.next(from: candidates, at: date) else { return nil }
            scheduler.record(item, correct: !wrong.contains(item), at: date)
            return item
        }
    }

    @Test("No candidates, no item")
    func noCandidates() {
        var scheduler = ReviewScheduler(generator: SeededGenerator(seed: 1))
        #expect(scheduler.next(from: [], at: start) == nil)
        #expect(scheduler.next(from: ["a"], at: start) == "a")
        #expect(scheduler.next(from: [], at: start) == nil)
    }

    @Test("New items come in a random order that the seed replays, never the same twice in a row")
    func newItems() {
        var first = ReviewScheduler(generator: SeededGenerator(seed: 7))
        var second = ReviewScheduler(generator: SeededGenerator(seed: 7))
        var other = ReviewScheduler(generator: SeededGenerator(seed: 8))
        let order = run(&first, 10, from: items, at: start)
        #expect(Set(order) == Set(items))
        #expect(order == run(&second, 10, from: items, at: start))
        #expect(order != run(&other, 10, from: items, at: start))
        #expect(order != items)
        let more = run(&first, 50, from: items, at: start)
        #expect(zip([order.last!] + more, more).allSatisfy { $0 != $1 })
    }

    @Test("A missed item comes back after 3 to 5 other questions", arguments: 0..<40)
    func missedItemReturns(seed: UInt64) {
        var scheduler = ReviewScheduler(generator: SeededGenerator(seed: seed))
        let first = scheduler.next(from: items, at: start)!
        scheduler.record(first, correct: false, at: start)
        let after = run(&scheduler, 8, from: items, at: start)
        let gap = after.firstIndex(of: first)
        #expect(gap.map { (3...5).contains($0) } == true)
        #expect(scheduler.book[first]?.box == 1)
    }

    @Test("Every gap from 3 to 5 occurs")
    func allGapsOccur() {
        let gaps = Set(
            (0..<40).map { seed in
                var scheduler = ReviewScheduler(generator: SeededGenerator(seed: UInt64(seed)))
                let first = scheduler.next(from: items, at: start)!
                scheduler.record(first, correct: false, at: start)
                return run(&scheduler, 8, from: items, at: start).firstIndex(of: first)!
            }
        )
        #expect(gaps == [3, 4, 5])
    }

    @Test("Missed items come back in the order they become eligible, before anything else")
    func retriesFirst() {
        let config = MasteryConfig(intervalDays: [1, 2, 4, 8, 16], masteredBox: 3, retryGap: 1...1)
        var scheduler = ReviewScheduler(config: config, generator: SeededGenerator(seed: 3))
        let asked = run(&scheduler, 2, from: items, wrong: Set(items), at: start)
        let next = run(&scheduler, 2, from: items, at: start)
        #expect(next == asked)
        // Two missed items eligible at once: the one missed first comes first.
        var both = ReviewScheduler(config: config, generator: SeededGenerator(seed: 4))
        let missed = run(&both, 2, from: items, wrong: Set(items), at: start)
        let other = run(&both, 1, from: ["extra"], at: start)
        #expect(other == ["extra"])
        #expect(run(&both, 2, from: items, at: start) == missed)
    }

    @Test("Due items come first, lowest box then earliest due; then new items; then the rest")
    func dueOrder() {
        var book = MasteryBook()
        let earlier = start.addingTimeInterval(-10 * day)
        book.record("box2-due", correct: true, at: earlier)
        book.record("box2-due", correct: true, at: earlier)
        book.record("box1-late", correct: true, at: earlier.addingTimeInterval(60))
        book.record("box1-early", correct: true, at: earlier)
        book.record("box1-not-due", correct: true, at: start)
        var scheduler = ReviewScheduler(book: book, generator: SeededGenerator(seed: 5))
        let candidates = ["new", "box1-not-due", "box2-due", "box1-late", "box1-early"]
        let order = run(&scheduler, 5, from: candidates, at: start)
        #expect(order.prefix(4) == ["box1-early", "box1-late", "box2-due", "new"])
        // Only seen items that are not due are left; any of them but the one just asked.
        #expect(order[4] != "new")
    }

    @Test("Among the rest, lower boxes come up more often")
    func lowerBoxesMoreOften() {
        var book = MasteryBook()
        book.record("low", correct: true, at: start)
        for _ in 0..<5 { book.record("high", correct: true, at: start) }
        let picks = (0..<600).map { seed in
            var scheduler = ReviewScheduler(book: book, generator: SeededGenerator(seed: UInt64(seed)))
            return scheduler.next(from: ["high", "low"], at: start)!
        }
        let low = picks.count { $0 == "low" }
        // Weights 5 and 1: about 500 of 600.
        #expect((450...550).contains(low))
    }

    @Test("When only a waiting item is left it comes back early; a lone item repeats")
    func fallbacks() {
        var scheduler = ReviewScheduler(generator: SeededGenerator(seed: 9))
        let missed = run(&scheduler, 4, from: ["a", "b", "c"], wrong: ["a", "b", "c"], at: start)
        // The fourth question has only waiting items left: the one that waited longest comes back.
        #expect(missed.count == 4)
        #expect(missed[3] == missed[0])
        var lone = ReviewScheduler(generator: SeededGenerator(seed: 9))
        #expect(run(&lone, 3, from: ["a"], at: start) == ["a", "a", "a"])
        var locked = ReviewScheduler(generator: SeededGenerator(seed: 9))
        let first = locked.next(from: ["a", "b"], at: start)!
        locked.record(first, correct: false, at: start)
        #expect(run(&locked, 6, from: ["c", "d"], at: start).allSatisfy { $0 != first })
    }
}
