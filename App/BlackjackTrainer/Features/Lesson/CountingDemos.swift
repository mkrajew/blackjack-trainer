import BlackjackCore
import Charts
import DesignSystem
import SwiftUI
import TrainingKit

// The demos of chapter 3's lessons. Every number comes from the engine: `TrueCount` for the calculation, and
// rounds played by `CountingSimulation` (basic strategy players, a real shoe) for the charts.

/// Set a running count and decks remaining and watch the division and the rounding down.
struct TrueCountDemo: View {
    @State private var runningCount = 5.0
    @State private var decks = 2.5

    var body: some View {
        VStack(spacing: Spacing.s) {
            LessonTable {
                CalculationView(
                    calculation: TrueCountCalculation(runningCount: runningCount, decksRemaining: decks)
                )
                .foregroundStyle(Palette.onBoard)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Stepper(value: $runningCount, in: -15...15, step: 1) {
                LabeledContent {
                    Text(formattedCount(runningCount)).monospacedDigit()
                } label: {
                    Text("Running count", comment: "Board label in the chapter 3 drills")
                }
            }
            Stepper(value: $decks, in: 0.5...6, step: 0.5) {
                LabeledContent {
                    Text(formattedDecks(decks)).monospacedDigit()
                } label: {
                    Text("Decks remaining", comment: "Board label in the chapter 3 drills")
                }
            }
        }
        .animation(Motion.standard, value: runningCount)
        .animation(Motion.standard, value: decks)
    }
}

/// The engine plays 100 rounds from a 6-deck shoe cut at 75 % and 100 from a continuous shuffling machine; a bar
/// per round shows the true count before it.
struct ShoeVersusMachineDemo: View {
    private static let rounds = 100
    /// True counts the chart has room for; the demo shows a shoe that stays within them.
    private static let shownRange = -6...6

    @State private var seed = UInt64.random(in: .min ... .max)
    @State private var shoe: [Int] = []
    @State private var machine: [Int] = []

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            chart(
                Text("Shoe with a cut card", comment: "Shoe versus machine demo: chart title"),
                counts: shoe)
            chart(
                Text("Continuous shuffling machine", comment: "Shoe versus machine demo: chart title"),
                counts: machine)
            Button {
                seed = UInt64.random(in: .min ... .max)
            } label: {
                Label {
                    Text("Simulate again", comment: "Lesson demo button: play the rounds again")
                } icon: {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .buttonStyle(.secondary)
        }
        .task(id: seed) {
            let seed = seed
            let rounds = Self.rounds
            let range = Self.shownRange
            let result = await Task.detached(priority: .userInitiated) { () -> ([Int], [Int])? in
                guard let advisor = try? StrategyAdvisor(rules: .standard, countingSystem: nil) else { return nil }
                let simulation = CountingSimulation(advisor: advisor)
                // Real shoes, all of them: a shoe whose count leaves the chart is set aside for the next one, so
                // every bar fits. Such shoes are rare, so a few tries are enough.
                var generator = SeededGenerator(seed: seed)
                var shoe: [Int] = []
                for _ in 0..<50 {
                    shoe = simulation.trueCounts(
                        mode: .cutCard(penetration: RuleSet.standard.penetration), rounds: rounds,
                        seed: generator.next())
                    if shoe.allSatisfy(range.contains) { break }
                }
                return (shoe, simulation.trueCounts(mode: .continuousShuffle, rounds: rounds, seed: seed))
            }.value
            guard let result else { return }
            withAnimation(Motion.standard) { (shoe, machine) = result }
        }
    }

    private func chart(_ title: Text, counts: [Int]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            title
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
            Chart {
                if isFlat(counts) {
                    // Bars of height zero would be invisible and look like a chart that never loaded.
                    RuleMark(y: .value(String(localized: "True count", comment: "Count to bet step"), 0))
                        .lineStyle(StrokeStyle(lineWidth: 2))
                        .foregroundStyle(Palette.textPrimary)
                        .annotation(position: .bottom, alignment: .center, spacing: Spacing.xs) {
                            Text(
                                "Always 0: the cards go back after every round",
                                comment: "Shoe versus machine demo: note on the flat machine chart"
                            )
                            .font(.caption2)
                            .foregroundStyle(Palette.textTertiary)
                        }
                } else {
                    ForEach(Array(counts.enumerated()), id: \.offset) { round, trueCount in
                        BarMark(
                            x: .value(String(localized: "Round", comment: "Chart axis: round number"), round + 1),
                            y: .value(String(localized: "True count", comment: "Count to bet step"), trueCount)
                        )
                        .foregroundStyle(trueCount >= 2 ? Palette.accent : Palette.textTertiary)
                    }
                }
                RuleMark(y: .value(String(localized: "True count", comment: "Count to bet step"), 2))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundStyle(Palette.textSecondary)
            }
            .chartYScale(domain: -6...8)
            .chartYAxis {
                AxisMarks(position: .trailing, values: [-5, 0, 5])
                // 2 is where the dashed line sits: a label only, so no grid line covers it.
                AxisMarks(position: .trailing, values: [2]) { _ in
                    AxisValueLabel()
                }
            }
            .chartXAxis(.hidden)
            .frame(height: 110)
            Text(highlights(counts))
                .textRole(.footnote)
                .foregroundStyle(Palette.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(Text(highlights(counts)))
    }

    /// Every round at a true count of 0, as with a shuffling machine.
    private func isFlat(_ counts: [Int]) -> Bool {
        !counts.isEmpty && counts.allSatisfy { $0 == 0 }
    }

    private func highlights(_ counts: [Int]) -> String {
        let high = counts.max() ?? 0
        let good = counts.count { $0 >= 2 }
        return String(
            localized:
                "Highest true count \(high.formatted(.signedCount)) · \(good) of \(counts.count) rounds at +2 or more",
            comment: "Shoe versus machine demo, e.g. 'Highest true count +5 · 14 of 100 rounds at +2 or more'")
    }
}

/// A slider moves the cut card from 50 % to 85 % of the shoe; the engine's rounds show how often the true count
/// reaches +2.
struct PenetrationDemo: View {
    private static let steps = Array(stride(from: 50, through: 85, by: 5))
    private static let rounds = 2000

    @State private var cutPercent = 75
    @State private var shares: [Int: Double] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            LessonTable {
                CutCardBar(penetration: Double(cutPercent) / 100)
                Group {
                    if let share = shares[cutPercent] {
                        Text(
                            "\(share, format: .percent.precision(.fractionLength(0))) of rounds at true count +2 or more",
                            comment: "Penetration demo, e.g. '12 % of rounds at true count +2 or more'")
                    } else {
                        ProgressView()
                    }
                }
                .textRole(.rowTitle)
                .multilineTextAlignment(.center)
                .contentTransition(.numericText())
            }
            Slider(
                value: Binding {
                    Double(cutPercent)
                } set: {
                    cutPercent = Int($0.rounded())
                },
                in: 50...85, step: 5
            ) {
                Text("Penetration", comment: "Penetration demo slider")
            } minimumValueLabel: {
                Text(verbatim: "50 %")
            } maximumValueLabel: {
                Text(verbatim: "85 %")
            }
            .accessibilityValue(Text(Double(cutPercent) / 100, format: .percent.precision(.fractionLength(0))))
            if shares.count == Self.steps.count {
                Chart(Self.steps, id: \.self) { step in
                    BarMark(
                        x: .value(String(localized: "Penetration", comment: "Penetration demo slider"), "\(step) %"),
                        y: .value(String(localized: "Share", comment: "Chart axis: share of rounds"), shares[step] ?? 0)
                    )
                    .foregroundStyle(step == cutPercent ? Palette.accent : Palette.textTertiary)
                }
                .chartYAxis {
                    AxisMarks(format: FloatingPointFormatStyle<Double>.Percent().precision(.fractionLength(0)))
                }
                .frame(height: 120)
                .accessibilityHidden(true)
            }
        }
        .animation(Motion.standard, value: cutPercent)
        .task {
            let steps = Self.steps
            let rounds = Self.rounds
            let result = await Task.detached(priority: .userInitiated) { () -> [Int: Double] in
                guard let advisor = try? StrategyAdvisor(rules: .standard, countingSystem: nil) else { return [:] }
                let simulation = CountingSimulation(advisor: advisor)
                var shares: [Int: Double] = [:]
                for step in steps {
                    shares[step] = simulation.share(
                        atLeast: 2, penetration: Double(step) / 100, rounds: rounds, seed: 2026)
                }
                return shares
            }.value
            withAnimation(Motion.standard) { shares = result }
        }
    }
}

/// The shoe as a bar: the part dealt before the cut card in amber, the rest never played.
private struct CutCardBar: View {
    let penetration: Double

    var body: some View {
        VStack(spacing: Spacing.xs) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.timerTrack)
                    Capsule().fill(Palette.cardBack)
                        .frame(width: proxy.size.width * penetration)
                }
            }
            .frame(height: 14)
            Text(
                "The cut card after \(penetration, format: .percent.precision(.fractionLength(0))) of the shoe",
                comment: "Penetration demo, e.g. 'The cut card after 75 % of the shoe'"
            )
            .textRole(.footnote)
            .foregroundStyle(Palette.onBoardSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("True count demo") {
    TrueCountDemo()
        .padding()
}

#Preview("Shoe versus machine") {
    ScrollView {
        ShoeVersusMachineDemo()
            .padding()
    }
}

#Preview("Penetration, dark") {
    PenetrationDemo()
        .padding()
        .preferredColorScheme(.dark)
}
