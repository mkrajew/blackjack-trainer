import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Deviations drill")
struct DeviationsDrillTests {
    static let advisor = try! StrategyAdvisor(rules: .standard)
    static let noSurrender: RuleSet = {
        var rules = RuleSet.standard
        rules.surrender = .none
        return rules
    }()
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    func drill(
        advisor: StrategyAdvisor = advisor,
        selection: DeviationsDrill.Selection = .progressive,
        book: MasteryBook = MasteryBook(),
        level: Int = 1,
        seed: UInt64 = 1
    ) -> DeviationsDrill {
        DeviationsDrill(advisor: advisor, selection: selection, book: book, level: level, date: start, seed: seed)
    }

    func questions(_ drill: inout DeviationsDrill, _ count: Int) -> [DeviationsDrill.Question] {
        (0..<count).compactMap { _ in
            guard case .ask(let prompt) = drill.nextStep() else { return nil }
            return prompt.question
        }
    }

    func book(mastering groups: Set<DeviationSituation.Group>) -> MasteryBook {
        var book = MasteryBook()
        for situation in drill().situations where groups.contains(situation.group) {
            for _ in 0..<3 { book.record(situation.id, correct: true, at: start) }
        }
        return book
    }

    @Test("The ladder follows D21")
    func ladder() {
        #expect(DeviationsDrill.ladder.map(\.showsTotal) == [true, true, false, false, false])
        #expect(DeviationsDrill.ladder.map(\.timeLimit) == [10, 8, 7, 5, 4].map { .seconds($0) })
        #expect(DeviationsDrill.ladder.map(\.spread) == [3, 2, 2, 2, 1])
    }

    @Test("Both sides of every deviation, in four groups; no surrenders at a table without surrender")
    func situations() {
        let all = drill().situations
        #expect(all.count == 44)
        #expect(Set(all.map(\.id)).count == 44)
        #expect(DeviationSituation.Group.allCases.map { group in all.count { $0.group == group } } == [10, 14, 12, 8])
        #expect(all.first?.subject == .insurance)
        let without = DeviationSituation.builtIn(rules: Self.noSurrender)
        #expect(without.count == 36)
        #expect(!without.contains { $0.group == .surrender })
    }

    @Test(
        "Every question is on its side of the index, within the level's spread, and the answer is the advisor's",
        arguments: [RuleSet.standard, noSurrender], 1...5
    )
    func answers(rules: RuleSet, level: Int) throws {
        let advisor = try StrategyAdvisor(rules: rules)
        var drill = drill(advisor: advisor, selection: .random, level: level)
        let spread = DeviationsDrill.ladder[level - 1].spread
        for question in questions(&drill, drill.situations.count * 8) {
            let situation = question.situation
            let distance = question.trueCount - situation.index
            #expect(
                situation.side == .atOrAbove ? (0..<spread).contains(distance) : (-spread...(-1)).contains(distance))
            #expect(question.dealerUpCard.rank.isTenValued == situation.subject.dealer.isTenValued)

            let right: DeviationsDrill.Answer =
                question.isInsurance
                ? .insurance(advisor.takesInsurance(trueCount: question.trueCount))
                : .play(
                    advisor.action(
                        for: question.hand, dealerUpCard: question.dealerUpCard.rank,
                        trueCount: question.trueCount))
            let evaluation = drill.evaluate(right, to: question)
            let feedback = evaluation.feedback
            #expect(evaluation.correct)
            #expect(feedback.answer == right)
            // The two sides of the index give different answers: one is the deviation, the other basic strategy.
            #expect(feedback.departure != feedback.basic, "\(situation.id)")
            #expect(
                feedback.answer == (situation.side == feedback.departureSide ? feedback.departure : feedback.basic),
                "\(situation.id) at \(question.trueCount)")
            #expect(!drill.evaluate(nil, to: question).correct)
        }
    }

    @Test("Hands match their row; three cards only where surrender would preempt the play")
    func hands() throws {
        for rules in [RuleSet.standard, Self.noSurrender] {
            var drill = drill(advisor: try StrategyAdvisor(rules: rules), selection: .random)
            var threeCardRows: Set<String> = []
            for question in questions(&drill, drill.situations.count * 8) {
                let hand = question.hand
                switch question.situation.subject.row {
                case .hard(let total):
                    #expect(hand.total == total && !hand.isSoft)
                case .pair(let rank):
                    #expect(hand.pairRank.map { $0.isTenValued == rank.isTenValued } == true)
                case .soft(let total):
                    #expect(hand.total == total && hand.isSoft)
                case nil:
                    #expect(question.cards.count == 2 && hand.total < 21)
                }
                if question.cards.count == 3 {
                    threeCardRows.insert(question.situation.id)
                } else {
                    #expect(question.cards.count == 2)
                }
            }
            let expected: Set<String> =
                rules.surrender == .late
                ? Set(
                    ["hard-16-vs-T", "hard-15-vs-T", "hard-16-vs-9"].flatMap {
                        ["dev-\($0)-atOrAbove", "dev-\($0)-below"]
                    })
                : []
            #expect(threeCardRows == expected)
        }
    }

    @Test("The groups join one by one as the one before is mastered")
    func progression() {
        #expect(drill().activeGroups == [.keyPlays])
        #expect(drill(book: book(mastering: [.keyPlays])).activeGroups == [.keyPlays, .doublesAndTwelves])
        #expect(
            drill(book: book(mastering: [.keyPlays, .doublesAndTwelves, .remaining])).activeGroups
                == DeviationSituation.Group.allCases)
        // Only the active groups are asked.
        var first = drill()
        #expect(questions(&first, 30).allSatisfy { $0.situation.group == .keyPlays })
    }

    @Test("The exam: 40 different situations at level 4, passed from 37")
    func exam() throws {
        let exam = try #require(try Curriculum.builtIn().chapter("deviations")?.exam)
        #expect(exam == Exam(drill: .deviations, level: 4, questions: 40, passAt: 37, checks: 0))
        var drill = exam.deviations(advisor: Self.advisor, date: start, seed: 3)
        let asked = questions(&drill, exam.questions)
        #expect(Set(asked.map(\.situation.id)).count == 40)
        #expect(asked.allSatisfy { !$0.showsTotal })
    }

    @Test("An exam review names the missed groups and practises the deviations drill")
    func review() {
        let missed = Curriculum.standardDeviations.filter { $0.group == .surrender }.prefix(2)
        let result = ExamResult(
            chapter: "deviations", passed: false, correct: 38, questions: 40, date: start,
            mistakes: missed.map(\.id))
        let review = ExamReview(result: result, situations: [])
        #expect(review.areas == [.deviations(.surrender, missed: Array(missed))])
        #expect(review.practice == PracticeSetup(drill: .deviations))
    }

    // MARK: - The deviation test vectors

    struct Vectors: Decodable {
        struct Play: Decodable {
            var hand: [String]
            var dealer: Rank
            var tc: Int?
            var expected: String
        }

        struct Insurance: Decodable {
            var tc: Int?
            var expected: Bool
        }

        var vectors: [Play]
        var insurance: [Insurance]
    }

    /// The vectors BlackjackCore checks the advisor against.
    static func vectors() throws -> Vectors {
        let url = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "BlackjackCoreTests/Vectors/deviations-hi-lo-6D-S17-DAS-LS.json")
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    @Test("The drill's right answers match the deviation test vectors")
    func testVectors() throws {
        let vectors = try Self.vectors()
        let drill = drill()
        let situation = drill.situations[0]
        let codes: [String: PlayerAction] = ["H": .hit, "S": .stand, "D": .double, "P": .split, "R": .surrender]
        var checked = 0
        for vector in vectors.vectors {
            guard let tc = vector.tc else { continue }
            let other = try #require(drill.situations.first { $0.subject != .insurance })
            let question = DeviationsDrill.Question(
                situation: other, trueCount: tc, cards: vector.hand.map { Card(code: $0 + "s")! },
                dealerUpCard: Card(vector.dealer, .hearts), showsTotal: false)
            let expected = try #require(codes[vector.expected])
            #expect(drill.evaluate(.play(expected), to: question).correct, "\(vector.hand) v \(vector.dealer) at \(tc)")
            checked += 1
        }
        #expect(checked > 60)
        for vector in vectors.insurance {
            guard let tc = vector.tc else { continue }
            let question = DeviationsDrill.Question(
                situation: situation, trueCount: tc, cards: [Card(.ten, .spades), Card(.seven, .clubs)],
                dealerUpCard: Card(.ace, .hearts), showsTotal: false)
            #expect(drill.evaluate(.insurance(vector.expected), to: question).correct, "insurance at \(tc)")
        }
    }
}
