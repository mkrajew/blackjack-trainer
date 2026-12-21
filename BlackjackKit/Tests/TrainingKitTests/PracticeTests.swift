import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Practice")
struct PracticeTests {
    static let chart = try! StrategyChart.builtIn(for: .standard)
    static let curriculum = try! Curriculum.builtIn()
    static let situations = StrategySituation.all(in: chart)

    // MARK: Session pause

    @Test("Time paused during a question does not count towards the answer")
    func pausedTimeIsLeftOut() async {
        let time = ManualClock()
        let session = TrainingSession(
            drill: ScriptedDrill(steps: [.ask(DrillPrompt(7, item: "seven", timeLimit: TimeLimit(.seconds(3))))]),
            clock: time.clock
        )
        var events = session.events.makeAsyncIterator()
        await session.start()
        _ = await events.next()
        time.advance(by: .seconds(1))
        #expect(await session.pause())
        #expect(await session.isPaused)
        time.advance(by: .seconds(60))
        #expect(await session.submit(7) == false)
        #expect(await session.advance() == false)
        #expect(await session.resume())
        time.advance(by: .seconds(1))
        #expect(await session.submit(7))
        guard case .answerEvaluated(let result) = await events.next() else {
            Issue.record("Expected the answer")
            return
        }
        #expect(result.record.responseTime == .seconds(2))
        #expect(result.record.correct)
    }

    @Test("Pausing twice or resuming without a pause does nothing")
    func pauseIsIdempotent() async {
        let session = TrainingSession(drill: ScriptedDrill(steps: []))
        #expect(await session.resume() == false)
        #expect(await session.pause())
        #expect(await session.pause() == false)
        #expect(await session.resume())
    }

    // MARK: Practice setup

    @Test("An adaptive session resumes the stored level and stores its state")
    func adaptiveSetup() async {
        let setup = PracticeSetup(drill: .hiLoValues)
        let stored = AdaptiveController.State(level: 3, recent: [true])
        #expect(setup.startLevel(stored: stored) == 3)
        #expect(setup.startLevel(stored: nil) == 1)
        let session = setup.session(CardValuesDrill(seed: 1), stored: stored)
        let summary = await runSession(session) { _ in 0 }
        #expect(summary?.startLevel == 3)
        #expect(summary?.records.count == DrillKind.hiLoValues.questionsPerSession)
        #expect(summary?.adaptiveState != nil)
    }

    @Test("A fixed level session keeps its level and stores no adaptive state")
    func fixedSetup() async {
        let setup = PracticeSetup(drill: .hiLoValues, level: .fixed(4))
        let stored = AdaptiveController.State(level: 1)
        #expect(setup.startLevel(stored: stored) == 4)
        #expect(PracticeSetup(drill: .hiLoValues, level: .fixed(99)).startLevel(stored: nil) == 5)
        let session = setup.session(CardValuesDrill(seed: 1), stored: stored)
        let summary = await runSession(session) { _ in 0 }
        #expect(summary?.adaptiveState == nil)
        #expect(summary?.records.allSatisfy { $0.level == 4 } == true)
        var progress = LearnerProgress()
        progress.record(summary!)
        #expect(progress.highestLevels[.hiLoValues] == nil)
    }

    @Test("Flashcard categories: none chosen is progressive, an empty choice is every category")
    func flashcardSelection() {
        #expect(PracticeSetup(drill: .strategyFlashcards).flashcardSelection == .progressive)
        #expect(
            PracticeSetup(drill: .strategyFlashcards, categories: [.soft]).flashcardSelection == .categories([.soft]))
        #expect(
            PracticeSetup(drill: .strategyFlashcards, categories: []).flashcardSelection
                == .categories(Set(StrategySituation.Category.allCases)))
    }

    // MARK: Chart fragment and rule

    @Test("The fragment shows the hand's row between its neighbours, from the chart")
    func fragment() {
        let fragment = StrategyChartFragment(chart: Self.chart, row: .soft(17), dealer: .queen)
        #expect(fragment.rows.map(\.row) == [.soft(16), .soft(17), .soft(18)])
        #expect(fragment.highlightedRow == .soft(17))
        #expect(fragment.highlightedColumn == .ten)
        #expect(fragment.columns == StrategyChart.dealerColumns)
        for row in fragment.rows {
            #expect(row.codes == StrategyChart.dealerColumns.map { Self.chart.code(row.row, dealer: $0) })
        }
    }

    @Test("At the edge of the drill's range the fragment still has three rows")
    func fragmentEdges() {
        #expect(
            StrategyChartFragment(chart: Self.chart, row: .hard(5), dealer: .two).rows.map(\.row)
                == [.hard(5), .hard(6), .hard(7)])
        #expect(
            StrategyChartFragment(chart: Self.chart, row: .soft(20), dealer: .two).rows.map(\.row)
                == [.soft(18), .soft(19), .soft(20)])
        #expect(
            StrategyChartFragment(chart: Self.chart, row: .pair(.ace), dealer: .two).rows.map(\.row)
                == [.pair(.nine), .pair(.ten), .pair(.ace)])
        #expect(StrategyChartFragment(chart: Self.chart, row: .hard(4), dealer: .two).rows.map(\.row) == [.hard(4)])
    }

    @Test("The rule groups dealer cards by play, the hand's play first")
    func rule() throws {
        let chart = try testChart([
            "soft 17 vs 3": "Ds", "soft 17 vs 4": "Dh", "soft 17 vs 5": "Dh", "soft 17 vs 6": "Dh",
            "soft 17 vs 2": "H", "soft 17 vs 7": "H", "soft 17 vs 8": "H", "soft 17 vs 9": "H", "soft 17 vs T": "H",
            "soft 17 vs A": "H",
        ])
        let rule = StrategyRule(chart: chart, row: .soft(17), dealer: .four)
        #expect(rule.parts.map(\.play) == [.double, .hit])
        #expect(rule.parts[0].runs == [Rank.three...Rank.six])
        #expect(rule.parts[1].runs == [Rank.two...Rank.two, Rank.seven...Rank.ace])
        let hitFirst = StrategyRule(chart: chart, row: .soft(17), dealer: .ace)
        #expect(hitFirst.parts.map(\.play) == [.hit, .double])
        let single = StrategyRule(chart: chart, row: .soft(19), dealer: .two)
        #expect(single.parts == [StrategyRule.Part(play: .stand, runs: [Rank.two...Rank.ace])])
    }

    @Test("Compound codes are named by their first play")
    func codePlays() {
        #expect(StrategyChart.Code.doubleOrStand.play == .double)
        #expect(StrategyChart.Code.splitIfDAS.play == .split)
        #expect(StrategyChart.Code.surrenderOrStand.play == .surrender)
    }

    // MARK: Summary and milestones

    func record(_ correct: Bool) -> AnswerRecord {
        AnswerRecord(drill: .hiLoValues, item: "x", correct: correct, responseTime: .seconds(1), level: 1, date: .now)
    }

    @Test("The best streak is the longest run of right answers")
    func bestStreak() {
        let summary = SessionSummary(
            drill: .hiLoValues, records: [true, true, false, true, true, true, false].map(record), startLevel: 1,
            endLevel: 1)
        #expect(summary.bestStreak == 3)
        #expect(SessionSummary(drill: .hiLoValues, records: [], startLevel: 1, endLevel: 1).bestStreak == 0)
    }

    @Test("Each drill works towards the first milestone of its chapter it has not reached")
    func nextMilestone() {
        let curriculum = Self.curriculum
        var progress = LearnerProgress()
        #expect(curriculum.chapter(of: .runningCount)?.id == "running-count")
        #expect(
            curriculum.nextMilestone(for: .runningCount, progress: progress, situations: Self.situations)?.id
                == "single-cards")
        #expect(
            curriculum.nextMilestone(for: .strategyFlashcards, progress: progress, situations: Self.situations)?.id
                == "hard")
        progress.highestLevels[.runningCount] = 3
        let fast = curriculum.nextMilestone(for: .runningCount, progress: progress, situations: Self.situations)
        #expect(fast?.id == "fast-cards")
        #expect(curriculum.share(of: fast!, progress: progress, situations: Self.situations) == 3.0 / 5.0)
        progress.highestLevels[.runningCount] = 8
        #expect(curriculum.nextMilestone(for: .runningCount, progress: progress, situations: Self.situations) == nil)
    }

    @Test("Practice offers the drills of unlocked chapters only")
    func practiceChapters() {
        var progress = LearnerProgress(passedExams: ["the-game": .now])
        #expect(Self.curriculum.practiceChapters(progress: progress).map(\.id) == ["basic-strategy"])
        progress.passedExams["basic-strategy"] = .now
        #expect(
            Self.curriculum.practiceChapters(progress: progress).map(\.id) == ["basic-strategy", "running-count"])
    }
}
