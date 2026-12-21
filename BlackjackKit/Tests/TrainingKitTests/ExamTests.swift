import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Exams")
struct ExamTests {
    static let curriculum = try! Curriculum.builtIn()
    static let advisor = try! StrategyAdvisor(rules: .standard, countingSystem: nil)
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    var strategyExam: Exam { Self.curriculum.chapter("basic-strategy")!.exam! }
    var countingExam: Exam { Self.curriculum.chapter("running-count")!.exam! }

    /// Plays the chapter 1 exam: `wrong` answers wrong, `late` answers right but after `delay`, the rest right
    /// within it.
    func strategy(wrong: Int = 0, late: Int = 0, delay: Duration = .seconds(3)) async -> SessionSummary? {
        let time = ManualClock()
        let drill = strategyExam.strategyFlashcards(advisor: Self.advisor, date: start, seed: 7)
        let session = strategyExam.session(drill, clock: time.clock)
        var asked = 0
        await session.start()
        for await event in session.events {
            switch event {
            case .askQuestion(let prompt):
                #expect(prompt.timeLimit == TimeLimit(.seconds(3)))
                #expect(!prompt.question.showsTotal)
                asked += 1
                let right = Self.advisor.action(
                    for: prompt.question.hand, dealerUpCard: prompt.question.dealerUpCard.rank)
                let answer = asked <= wrong ? PlayerAction.allCases.first { $0 != right } : right
                time.advance(by: asked <= wrong + late && asked > wrong ? delay + .milliseconds(1) : delay)
                await session.submit(answer)
            case .answerEvaluated(let result):
                #expect(result.feedback == nil)
                #expect(result.record.level == 5)
                await session.advance()
            case .finished(let summary):
                return summary
            default:
                Issue.record("Unexpected \(event)")
            }
        }
        return nil
    }

    @Test("Chapter 1 exam: 50 hands, 3 s each, passed from 48 right")
    func strategyExamPassMark() async {
        let perfect = await strategy()
        #expect(perfect?.records.count == 50)
        #expect(Set(perfect?.records.map(\.item) ?? []).count > 40)
        #expect(strategyExam.grade(perfect!, chapter: "basic-strategy", date: start).passed)

        let two = await strategy(wrong: 2)
        let passed = strategyExam.grade(two!, chapter: "basic-strategy", date: start)
        #expect(passed.passed && passed.correct == 48 && passed.questions == 50)
        #expect(passed.mistakes == two!.records.prefix(2).map(\.item))

        let three = await strategy(wrong: 2, late: 1)
        let failed = strategyExam.grade(three!, chapter: "basic-strategy", date: start)
        #expect(!failed.passed && failed.correct == 47)
        #expect(three!.records[2].timedOut)
    }

    @Test("An exam ended early counts the missing answers as wrong")
    func endedEarly() {
        let records = (0..<48).map { _ in
            AnswerRecord(
                drill: .strategyFlashcards, item: "x", correct: true, responseTime: .seconds(1), level: 5, date: start)
        }
        let summary = SessionSummary(
            drill: .strategyFlashcards, records: records, startLevel: 5, endLevel: 5, endedEarly: true)
        #expect(strategyExam.grade(summary, chapter: "basic-strategy", date: start).passed)
        let short = SessionSummary(
            drill: .strategyFlashcards, records: Array(records.prefix(47)), startLevel: 5, endLevel: 5, endedEarly: true
        )
        #expect(!strategyExam.grade(short, chapter: "basic-strategy", date: start).passed)
    }

    /// Plays the chapter 2 exam, flipping a card every `flip`; `wrongCheck` answers the first check wrong.
    func counting(flip: Duration, wrongCheck: Bool = false) async -> SessionSummary? {
        let time = ManualClock()
        let session = countingExam.session(countingExam.deckCountdown(seed: 4), clock: time.clock)
        var counter = Counter(system: .hiLo, decks: 1)
        var checks = 0
        await session.start()
        for await event in session.events {
            switch event {
            case .showCards(let cards, _):
                counter.count(cards)
                time.advance(by: flip)
                await session.advance()
            case .askQuestion(let prompt):
                time.advance(by: .seconds(5))
                switch prompt.question {
                case .check:
                    checks += 1
                    let offset: Double = wrongCheck && checks == 1 ? 1 : 0
                    await session.submit(.count(counter.runningCount + offset))
                case .runningCount:
                    Issue.record("The exam hides a card")
                case .hiddenCardGroup:
                    await session.submit(.group(.init(tag: -counter.runningCount)))
                }
            case .answerEvaluated(let result):
                #expect(result.feedback == nil)
                await session.advance()
            case .finished(let summary):
                #expect(checks == 2)
                return summary
            default:
                Issue.record("Unexpected \(event)")
            }
        }
        return nil
    }

    @Test("Chapter 2 exam: a deck with a hidden card in 30 s and two checks, all three right")
    func countingExamPassMark() async {
        // 51 cards at 0.4 s plus 5 s for the final answer: 25.4 s; the checks' 10 s do not count.
        let fast = await counting(flip: .milliseconds(400))
        #expect(fast?.records.count == 3)
        #expect(countingExam.grade(fast!, chapter: "running-count", date: start).passed)
        let wrongCheck = await counting(flip: .milliseconds(400), wrongCheck: true)
        #expect(!countingExam.grade(wrongCheck!, chapter: "running-count", date: start).passed)
        // 51 cards at 0.5 s plus 5 s: 30.5 s.
        let slow = await counting(flip: .milliseconds(500))
        let result = countingExam.grade(slow!, chapter: "running-count", date: start)
        #expect(!result.passed && result.correct == 2)
        #expect(result.mistakes == [DeckCountdownDrill.hiddenCardItem])
    }
}
