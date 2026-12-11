import BlackjackCore
import DesignSystem
import OSLog
import SwiftUI
import TrainingKit

/// A chapter exam (or its test-out) from the start screen to the result, shown as a full-screen cover.
///
/// The start screen states the conditions; the drill runs on its usual board at the exam's fixed level with no
/// feedback; the finished session is graded with `Exam.grade` and recorded with
/// ``TrainingStore/record(_:exam:finishedAt:)``, so a pass unlocks the next chapter. An exam closed before its
/// end is not graded or recorded. From "Not yet" the user can practise what to improve or try again (D18 E8).
struct ExamSessionView: View {
    let chapter: Chapter

    @Environment(AppSettings.self) private var settings
    @Environment(TrainingStore.self) private var training
    @Environment(\.dismiss) private var dismiss
    @State private var drill: LiveDrill?
    @State private var attempt = 0
    @State private var report: ExamReport?
    @State private var practice: PracticeSetup?
    @State private var unavailable = false

    var body: some View {
        Group {
            if let practice {
                DrillSessionView(setup: practice)
            } else if let report {
                NavigationStack {
                    ExamResultView(
                        report: report,
                        onDone: { dismiss() },
                        onTryAgain: showStart,
                        onPractice: { setup in withAnimation(Motion.standard) { practice = setup } }
                    )
                }
            } else if let drill {
                board(drill)
                    .id(attempt)
            } else if let exam = chapter.exam, !unavailable {
                NavigationStack {
                    ExamStartView(chapter: chapter, exam: exam, onStart: start)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button(role: .close) { dismiss() }
                            }
                        }
                }
            } else {
                NavigationStack {
                    ContentUnavailableView(
                        "Exam not available",
                        systemImage: "exclamationmark.triangle",
                        description: Text(
                            "This exam cannot run with your table rules or counting system. Check them in Settings.",
                            comment: "Exam screen when the drill cannot be built")
                    )
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button(role: .close) { dismiss() }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func board(_ drill: LiveDrill) -> some View {
        switch drill {
        case .strategyFlashcards(let runner, let chart):
            StrategyFlashcardsDrillView(
                runner: runner, chart: chart, subtitle: progressLine(runner.questionCount, runner.questionLimit),
                onFinish: finish)
        case .deckCountdown(let runner, let system):
            DeckCountdownDrillView(
                runner: runner, system: system,
                subtitle: String(localized: "Chapter exam", comment: "Exam board subtitle"),
                onFinish: finish)
        case .deviations(let runner):
            DeviationsDrillView(
                runner: runner, subtitle: progressLine(runner.questionCount, runner.questionLimit),
                onFinish: finish)
        case .rulesQuiz(let runner):
            RulesQuizDrillView(runner: runner, onFinish: finish)
        case .hiLoValues(let runner, let system):
            CardValuesDrillView(runner: runner, system: system, onFinish: finish)
        case .runningCount(let runner, let system, let decks):
            RunningCountDrillView(runner: runner, system: system, decks: decks, onFinish: finish)
        case .countToBet(let runner, let system, let decks):
            CountToBetDrillView(
                runner: runner, system: system, decks: decks,
                subtitle: progressLine(runner.questionCount, runner.questionLimit), onFinish: finish)
        case .decksRemaining(let runner, let decks):
            DecksRemainingDrillView(runner: runner, decks: decks, onFinish: finish)
        case .trueCount(let runner):
            TrueCountDrillView(runner: runner, onFinish: finish)
        case .betting(let runner, let ramp):
            BettingDrillView(runner: runner, ramp: ramp, onFinish: finish)
        case .casinoTable(let runner, let ramp):
            CasinoTableDrillView(
                runner: runner, ramp: ramp,
                subtitle: progressLine(CasinoTableDrillView.roundsSeen(runner), chapter.exam?.questions),
                onFinish: finish)
        }
    }

    private func progressLine(_ count: Int, _ limit: Int?) -> String {
        guard let limit else { return String(localized: "Chapter exam", comment: "Exam board subtitle") }
        let number = min(max(count, 1), limit)
        return String(
            localized: "Exam · \(number) of \(limit)",
            comment: "Exam board subtitle: the question number, e.g. 'Exam · 3 of 50'")
    }

    private func showStart() {
        withAnimation(Motion.standard) {
            drill = nil
            report = nil
        }
    }

    private func start() {
        guard let exam = chapter.exam,
            let drill = try? LiveDrill.exam(
                exam, rules: settings.rules, countingSystemID: settings.countingSystemID, betRamp: settings.betRamp)
        else {
            unavailable = true
            return
        }
        attempt += 1
        report = nil
        self.drill = drill
    }

    private func finish(_ outcome: DrillOutcome) {
        guard let exam = chapter.exam, !outcome.summary.endedEarly else {
            dismiss()
            return
        }
        let wasPassed = training.progress.passedExams[chapter.id] != nil
        let result = exam.grade(outcome.summary, chapter: chapter.id, date: .now)
        var saved = true
        do {
            try training.record(outcome.summary, exam: result)
        } catch {
            Logger.persistence.error("A finished exam could not be saved: \(error)")
            saved = false
        }
        let situations = (try? StrategyChart.builtIn(for: settings.rules)).map(StrategySituation.all(in:)) ?? []
        let curriculum = try? Curriculum.builtIn()
        let next = curriculum?.chapters.first { $0.number == chapter.number + 1 && $0.isAvailable }
        withAnimation(Motion.standard) {
            report = ExamReport(
                chapter: chapter,
                result: result,
                review: ExamReview(
                    result: result, situations: situations,
                    deviations: DeviationSituation.builtIn(
                        rules: settings.rules, countingSystem: settings.countingSystemID)),
                saved: saved,
                unlocked: result.passed && !wasPassed ? next : nil
            )
        }
    }
}

extension LiveDrill {
    /// The exam's session: its drill at the fixed level, no adaptation and no feedback (D18 E2, E4). Other drills
    /// run at the exam's level too, should a chapter ever use them.
    static func exam(
        _ exam: Exam,
        rules: RuleSet,
        countingSystemID: String,
        betRamp: BetRamp = .standard,
        now: Date = .now
    ) throws -> LiveDrill {
        let seed = UInt64.random(in: .min ... .max)

        func runner<D: Drill>(_ drill: D, pace: DrillRunner<D>.Pace = .init(), runTimeLimit: Duration? = nil)
            -> DrillRunner<D>
        {
            DrillRunner(
                session: exam.session(drill),
                level: exam.level,
                questionLimit: exam.questions,
                pace: pace,
                runTimeLimit: runTimeLimit
            )
        }

        switch exam.drill {
        case .strategyFlashcards:
            let advisor = try StrategyAdvisor(rules: rules, countingSystem: nil)
            return .strategyFlashcards(
                runner(exam.strategyFlashcards(advisor: advisor, date: now, seed: seed)), chart: advisor.chart)
        case .deckCountdown:
            let system = try CountingSystem.builtIn(id: countingSystemID)
            let timeLimit = DeckCountdownDrill.ladder[exam.level - 1].timeLimit
            return .deckCountdown(
                runner(
                    exam.deckCountdown(system: system, seed: seed), pace: .init(afterCorrect: nil),
                    runTimeLimit: timeLimit),
                system: system)
        case .deviations:
            let advisor = try StrategyAdvisor(rules: rules, countingSystem: countingSystemID)
            guard advisor.deviations != nil else { throw BuildError.noDeviations }
            return .deviations(runner(exam.deviations(advisor: advisor, date: now, seed: seed)))
        case .rulesQuiz:
            let advisor = try StrategyAdvisor(rules: rules, countingSystem: nil)
            return .rulesQuiz(runner(RulesQuizDrill(advisor: advisor, seed: seed)))
        case .hiLoValues:
            let system = try CountingSystem.builtIn(id: countingSystemID)
            return .hiLoValues(runner(CardValuesDrill(system: system, seed: seed)), system: system)
        case .runningCount:
            let system = try CountingSystem.builtIn(id: countingSystemID)
            return .runningCount(
                runner(RunningCountDrill(rules: rules, system: system, seed: seed)), system: system, decks: rules.decks)
        case .countToBet:
            let system = try CountingSystem.builtIn(id: countingSystemID)
            return .countToBet(
                runner(exam.countToBet(rules: rules, system: system, ramp: betRamp, seed: seed)),
                system: system, decks: rules.decks)
        case .decksRemaining:
            return .decksRemaining(runner(DecksRemainingDrill(rules: rules, seed: seed)), decks: rules.decks)
        case .trueCount:
            return .trueCount(runner(TrueCountDrill(rules: rules, seed: seed)))
        case .betting:
            return .betting(runner(BettingDrill(ramp: betRamp, seed: seed)), ramp: betRamp)
        case .casinoTable:
            let system = try CountingSystem.builtIn(id: countingSystemID)
            let advisor = try StrategyAdvisor(rules: rules, countingSystem: countingSystemID)
            let drill = exam.casinoTable(rules: rules, system: system, advisor: advisor, ramp: betRamp, seed: seed)
            return .casinoTable(
                DrillRunner(session: exam.session(drill), level: exam.level, questionLimit: nil),
                ramp: betRamp)
        }
    }
}

#Preview("Chapter 1 exam") {
    ExamSessionView(chapter: try! Curriculum.builtIn().chapters[0])
        .previewEnvironment()
}

#Preview("Chapter 3 exam") {
    ExamSessionView(chapter: try! Curriculum.builtIn().chapters[2])
        .previewEnvironment()
}

#Preview("Chapter 5 exam") {
    ExamSessionView(chapter: try! Curriculum.builtIn().chapters[4])
        .previewEnvironment()
}

#Preview("Chapter 2 exam, dark") {
    ExamSessionView(chapter: try! Curriculum.builtIn().chapters[1])
        .previewEnvironment()
        .preferredColorScheme(.dark)
}
