import BlackjackCore
import DesignSystem
import OSLog
import SwiftUI
import TrainingKit

/// A practice session from start to summary, shown as a full-screen cover.
///
/// Builds the drill from the user's rules, counting system and stored level, runs it on its board, records the
/// finished session with ``TrainingStore/record(_:exam:finishedAt:)`` (so the adaptive level carries over) and
/// shows the summary. A session closed before any answer is not recorded and just closes.
struct DrillSessionView: View {
    let setup: PracticeSetup

    @Environment(AppSettings.self) private var settings
    @Environment(TrainingStore.self) private var training
    @Environment(\.dismiss) private var dismiss
    @State private var drill: LiveDrill?
    @State private var buildError: LiveDrill.BuildError?
    @State private var report: SessionReport?
    @State private var attempt = 0

    var body: some View {
        Group {
            if let report {
                NavigationStack {
                    SessionSummaryView(report: report, onDone: { dismiss() }, onPracticeAgain: start)
                }
            } else if let drill {
                board(drill)
                    .id(attempt)
            } else if let buildError {
                NavigationStack {
                    BuildErrorView(error: buildError)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button(role: .close) { dismiss() }
                            }
                        }
                }
            } else {
                Color.clear.boardBackground()
            }
        }
        .onAppear {
            if drill == nil && buildError == nil { start() }
        }
    }

    @ViewBuilder
    private func board(_ drill: LiveDrill) -> some View {
        switch drill {
        case .rulesQuiz(let runner):
            RulesQuizDrillView(runner: runner, onFinish: finish)
        case .strategyFlashcards(let runner, let chart):
            StrategyFlashcardsDrillView(runner: runner, chart: chart, onFinish: finish)
        case .hiLoValues(let runner, let system):
            CardValuesDrillView(runner: runner, system: system, onFinish: finish)
        case .runningCount(let runner, let system, let decks):
            RunningCountDrillView(runner: runner, system: system, decks: decks, onFinish: finish)
        case .deckCountdown(let runner, let system):
            DeckCountdownDrillView(runner: runner, system: system, onFinish: finish)
        case .decksRemaining(let runner, let decks):
            DecksRemainingDrillView(runner: runner, decks: decks, onFinish: finish)
        case .trueCount(let runner):
            TrueCountDrillView(runner: runner, onFinish: finish)
        case .betting(let runner, let ramp):
            BettingDrillView(runner: runner, ramp: ramp, onFinish: finish)
        case .countToBet(let runner, let system, let decks):
            CountToBetDrillView(runner: runner, system: system, decks: decks, onFinish: finish)
        case .deviations(let runner):
            DeviationsDrillView(runner: runner, onFinish: finish)
        case .casinoTable(let runner, let ramp):
            CasinoTableDrillView(runner: runner, ramp: ramp, onFinish: finish)
        }
    }

    private func start() {
        do {
            drill = try LiveDrill.practice(
                setup,
                rules: settings.rules,
                countingSystemID: settings.countingSystemID,
                betRamp: settings.betRamp,
                progress: training.progress,
                stored: training.adaptiveState(for: setup.drill)
            )
            attempt += 1
            report = nil
        } catch {
            buildError = error
        }
    }

    private func finish(_ outcome: DrillOutcome) {
        guard !outcome.summary.records.isEmpty else {
            dismiss()
            return
        }
        let progressBefore = training.progress
        var saved = true
        do {
            try training.record(outcome.summary)
        } catch {
            Logger.persistence.error("A finished session could not be saved: \(error)")
            saved = false
        }
        let situations = (try? StrategyChart.builtIn(for: settings.rules)).map(StrategySituation.all(in:)) ?? []
        withAnimation(Motion.standard) {
            report = SessionReport(
                setup: setup,
                outcome: outcome,
                saved: saved,
                progress: training.progress,
                progressBefore: progressBefore,
                situations: situations,
                deviations: DeviationSituation.builtIn(rules: settings.rules, countingSystem: settings.countingSystemID)
            )
        }
    }
}

private struct BuildErrorView: View {
    let error: LiveDrill.BuildError

    var body: some View {
        switch error {
        case .noChart:
            ContentUnavailableView(
                "No strategy chart for these rules",
                systemImage: "tablecells.badge.ellipsis",
                description: Text(
                    "Strategy drills need a basic strategy chart for your table rules. Change the rules in Settings."))
        case .noDeviations:
            ContentUnavailableView(
                "No deviations for these rules",
                systemImage: "arrow.triangle.swap",
                description: Text(
                    "Deviations need a table with four to eight decks where the dealer stands on soft 17. Change the rules in Settings."
                ))
        case .noCountingSystem:
            ContentUnavailableView(
                "Counting system not available",
                systemImage: "number",
                description: Text("Pick another counting system in Settings."))
        }
    }
}

extension LiveDrill {
    /// A session for previews with standard rules and Hi-Lo, dealt by the engine as in the app; `level` fixes
    /// the level.
    static func preview(_ kind: DrillKind, level: Int? = nil) -> LiveDrill {
        let setup = PracticeSetup(drill: kind, level: level.map(PracticeSetup.Level.fixed) ?? .adaptive)
        return try! practice(
            setup,
            rules: .standard,
            countingSystemID: AppSettings.defaultCountingSystemID,
            progress: LearnerProgress(),
            stored: nil
        )
    }
}

#Preview("Session, card values") {
    DrillSessionView(setup: PracticeSetup(drill: .hiLoValues))
        .previewEnvironment()
}
