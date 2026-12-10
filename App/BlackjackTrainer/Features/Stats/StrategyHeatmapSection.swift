import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// The strategy chart of the user's rules coloured by flashcard mistakes, one part of the chart at a time, with the
/// legends and the hands answered wrong most often.
struct StrategyHeatmapSection: View {
    let heatmap: StrategyHeatmap

    @State private var part: StrategySituation.Category = .hard

    private static let parts: [StrategySituation.Category] = [.hard, .soft, .pairs]
    private static let weakestCount = 3

    var body: some View {
        let chart = StrategyHeatmapView(heatmap, part: part)
        VStack(alignment: .leading, spacing: Spacing.m) {
            StatsSectionHeader(
                title: Text("Strategy mistakes", comment: "Stats tab: title of the strategy heatmap"),
                subtitle: Text(
                    "How often you answer each hand wrong, from your latest \(StrategyHeatmap.recentAnswers) answers to it. The chart follows the rules in Settings.",
                    comment: "Stats tab: what the strategy heatmap shows, e.g. 'latest 10 answers'")
            )
            Picker(
                String(localized: "Hands", comment: "Stats tab: picker of the part of the strategy chart"),
                selection: $part
            ) {
                ForEach(Self.parts, id: \.self) { part in
                    Text(part.title).tag(part)
                }
            }
            .pickerStyle(.segmented)
            chart
            StrategyHeatmapLegend()
            StrategyChartLegend(chart.actions)
            if heatmap.trainedCount == 0 {
                Text(
                    "Practise strategy flashcards to fill in the chart.",
                    comment: "Stats tab: under an empty strategy heatmap"
                )
                .textRole(.callout)
                .foregroundStyle(Palette.textSecondary)
            }
            let weakest = heatmap.weakest(Self.weakestCount)
            if !weakest.isEmpty {
                MostMissed(hands: weakest)
                    .padding(.top, Spacing.s)
            }
        }
    }
}

/// The hands answered wrong most often, with the right play.
private struct MostMissed: View {
    let hands: [(row: StrategyChart.Row, dealer: Rank, cell: StrategyHeatmap.Cell)]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Most missed", comment: "Stats tab: the strategy hands answered wrong most often")
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            ForEach(hands.indices, id: \.self) { index in
                let hand = hands[index]
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.s) { content(hand) }
                    VStack(alignment: .leading, spacing: Spacing.xxs) { content(hand) }
                }
                .accessibilityElement(children: .combine)
                if index < hands.count - 1 {
                    Divider().overlay(Palette.separator)
                }
            }
        }
    }

    @ViewBuilder
    private func content(_ hand: (row: StrategyChart.Row, dealer: Rank, cell: StrategyHeatmap.Cell)) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(
                "\(hand.row.title) against \(hand.dealer.spokenName)",
                comment: "Stats tab: a strategy hand, e.g. 'Hard 16 against Ten'"
            )
            .textRole(.body)
            .foregroundStyle(Palette.textPrimary)
            Text(
                "\(hand.cell.mistakes) of \(hand.cell.answers) wrong",
                comment: "Stats tab: how often a hand was answered wrong, e.g. '3 of 10 wrong'"
            )
            .textRole(.secondary)
            .foregroundStyle(Palette.textSecondary)
        }
        Spacer(minLength: 0)
        ActionTag.legend(hand.cell.code.tag)
    }
}

extension StrategyHeatmap.Level {
    var heat: StrategyHeatmapView.Heat {
        switch self {
        case .untrained: .untrained
        case .none: .none
        case .low: .low
        case .medium: .medium
        case .high: .high
        }
    }
}

extension StrategyHeatmapView {
    /// One part of the heatmap: hard totals, soft totals or pairs (D17: the app maps engine values).
    init(_ heatmap: StrategyHeatmap, part: StrategySituation.Category) {
        let rows: [StrategyHeatmap.Row] =
            switch part {
            case .hard, .surrender: heatmap.hard
            case .soft: heatmap.soft
            case .pairs: heatmap.pairs
            }
        self.init(
            columns: heatmap.columns.map {
                StrategyChartFragmentView.Column(title: $0.symbol, spokenTitle: $0.spokenName)
            },
            rows: rows.map { row in
                Row(
                    title: row.row.header,
                    spokenTitle: row.row.title,
                    cells: row.cells.map {
                        Cell(action: $0.code.tag, heat: $0.level.heat, answers: $0.answers, mistakes: $0.mistakes)
                    }
                )
            }
        )
    }
}

#Preview("Strategy heatmap") {
    let chart = try! StrategyChart.builtIn(for: .standard)
    let situations = StrategySituation.all(in: chart)
    let start = Date.now.addingTimeInterval(-7 * 86_400)
    let records = situations.enumerated().flatMap { index, situation -> [AnswerRecord] in
        guard index % 4 != 3 else { return [] }
        return (0..<10).map { answer in
            AnswerRecord(
                drill: .strategyFlashcards, item: situation.id, correct: answer >= (index * 7) % 6,
                responseTime: .seconds(2), level: 2, date: start.addingTimeInterval(Double(index * 10 + answer)))
        }
    }
    ScrollView {
        StrategyHeatmapSection(heatmap: StrategyHeatmap(chart: chart, records: records))
            .padding(Spacing.m)
    }
    .background(Palette.background)
}
