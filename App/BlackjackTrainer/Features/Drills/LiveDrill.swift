import BlackjackCore
import Foundation
import TrainingKit

/// A drill session ready to show: the runner of the drill's type and what its screen needs from the engine.
///
/// Built from the user's settings and training record, so the session uses their rules and counting system and
/// starts at the stored level (D18 A4).
enum LiveDrill {
    case rulesQuiz(DrillRunner<RulesQuizDrill>)
    case strategyFlashcards(DrillRunner<StrategyFlashcardsDrill>, chart: StrategyChart)
    case hiLoValues(DrillRunner<CardValuesDrill>, system: CountingSystem)
    case runningCount(DrillRunner<RunningCountDrill>, system: CountingSystem, decks: Int)
    case deckCountdown(DrillRunner<DeckCountdownDrill>, system: CountingSystem)
    case decksRemaining(DrillRunner<DecksRemainingDrill>, decks: Int)
    case trueCount(DrillRunner<TrueCountDrill>)
    case betting(DrillRunner<BettingDrill>, ramp: BetRamp)
    case countToBet(DrillRunner<CountToBetDrill>, system: CountingSystem, decks: Int)
    case deviations(DrillRunner<DeviationsDrill>)
    case casinoTable(DrillRunner<CasinoTableDrill>, ramp: BetRamp)

    enum BuildError: Error {
        /// No basic strategy chart covers the user's rules.
        case noChart
        /// The selected counting system is not built in.
        case noCountingSystem
        /// No deviations cover the user's rules and counting system.
        case noDeviations
    }

    /// A practice session for `setup`.
    static func practice(
        _ setup: PracticeSetup,
        rules: RuleSet,
        countingSystemID: String,
        betRamp: BetRamp = .standard,
        progress: LearnerProgress,
        stored: AdaptiveController.State?,
        now: Date = .now
    ) throws(BuildError) -> LiveDrill {
        let seed = UInt64.random(in: .min ... .max)
        let level = setup.startLevel(stored: stored)
        let limit = setup.drill.questionsPerSession

        func runner<D: Drill>(_ drill: D, pace: DrillRunner<D>.Pace = .init(), runTimeLimit: Duration? = nil)
            -> DrillRunner<D>
        {
            DrillRunner(
                session: setup.session(drill, stored: stored),
                level: level,
                questionLimit: limit,
                pace: pace,
                runTimeLimit: runTimeLimit
            )
        }

        func advisor() throws(BuildError) -> StrategyAdvisor {
            do {
                return try StrategyAdvisor(rules: rules, countingSystem: nil)
            } catch {
                throw .noChart
            }
        }

        func system() throws(BuildError) -> CountingSystem {
            do {
                return try CountingSystem.builtIn(id: countingSystemID)
            } catch {
                throw .noCountingSystem
            }
        }

        switch setup.drill {
        case .casinoTable:
            let advisor: StrategyAdvisor
            do {
                advisor = try StrategyAdvisor(rules: rules, countingSystem: countingSystemID)
            } catch {
                throw .noChart
            }
            let drill = CasinoTableDrill(
                rules: rules, system: try system(), advisor: advisor, ramp: betRamp, seed: seed)
            return .casinoTable(
                runner(drill, pace: .init(afterCorrect: .milliseconds(500))), ramp: betRamp)
        case .deviations:
            let advisor: StrategyAdvisor
            do {
                advisor = try StrategyAdvisor(rules: rules, countingSystem: countingSystemID)
            } catch {
                throw .noChart
            }
            guard advisor.deviations != nil else { throw .noDeviations }
            let drill = DeviationsDrill(advisor: advisor, book: progress.mastery, date: now, seed: seed)
            return .deviations(runner(drill))
        case .rulesQuiz:
            return .rulesQuiz(runner(RulesQuizDrill(advisor: try advisor(), seed: seed)))
        case .strategyFlashcards:
            let advisor = try advisor()
            let drill = StrategyFlashcardsDrill(
                advisor: advisor,
                selection: setup.flashcardSelection,
                book: progress.mastery,
                date: now,
                seed: seed
            )
            return .strategyFlashcards(runner(drill), chart: advisor.chart)
        case .hiLoValues:
            let system = try system()
            return .hiLoValues(
                runner(CardValuesDrill(system: system, seed: seed), pace: .init(afterCorrect: .milliseconds(450))),
                system: system)
        case .runningCount:
            let system = try system()
            return .runningCount(
                runner(
                    RunningCountDrill(rules: rules, system: system, seed: seed),
                    pace: .init(afterCorrect: .seconds(1))),
                system: system,
                decks: rules.decks
            )
        case .deckCountdown:
            let system = try system()
            let timeLimit = DeckCountdownDrill.ladder[level - 1].timeLimit
            return .deckCountdown(
                runner(
                    DeckCountdownDrill(system: system, seed: seed), pace: .init(afterCorrect: nil),
                    runTimeLimit: timeLimit),
                system: system
            )
        case .decksRemaining:
            return .decksRemaining(
                runner(DecksRemainingDrill(rules: rules, seed: seed), pace: .init(afterCorrect: .milliseconds(600))),
                decks: rules.decks)
        case .trueCount:
            return .trueCount(
                runner(TrueCountDrill(rules: rules, seed: seed), pace: .init(afterCorrect: .milliseconds(600))))
        case .betting:
            return .betting(
                runner(BettingDrill(ramp: betRamp, seed: seed), pace: .init(afterCorrect: .milliseconds(600))),
                ramp: betRamp)
        case .countToBet:
            let system = try system()
            return .countToBet(
                runner(
                    CountToBetDrill(rules: rules, system: system, ramp: betRamp, seed: seed),
                    pace: .init(afterCorrect: .milliseconds(600))),
                system: system,
                decks: rules.decks)
        }
    }
}
