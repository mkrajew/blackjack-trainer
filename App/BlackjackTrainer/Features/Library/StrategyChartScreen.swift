import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// The basic strategy chart for the rules in Settings: hard hands, soft hands and pairs. Tapping a cell explains it.
struct StrategyChartScreen: View {
    @Environment(AppSettings.self) private var settings
    @State private var section: StrategyChartSection
    @State private var selection: Selection?

    init(section: StrategyChartSection = .hard) {
        _section = State(initialValue: section)
    }

    private struct Selection: Identifiable, Hashable {
        let row: StrategyChart.Row
        let dealer: Rank
        var id: Self { self }
    }

    var body: some View {
        Group {
            if let advisor = try? StrategyAdvisor(rules: settings.rules, countingSystem: nil) {
                chart(advisor)
            } else {
                ContentUnavailableView(
                    "No chart for these rules",
                    systemImage: "tablecells",
                    description: Text("No basic strategy chart covers your table rules yet. Change them in Settings."))
            }
        }
        .background(Palette.background)
        .navigationTitle("Strategy chart")
        .navigationBarTitleDisplayMode(.inline)
        .settingsToolbarButton()
    }

    private func chart(_ advisor: StrategyAdvisor) -> some View {
        let rows = section.rows
        let dealers = StrategyChart.dealerColumns
        let grid = StrategyChartFragmentView(
            columns: dealers.map { StrategyChartFragmentView.Column(title: $0.symbol, spokenTitle: $0.spokenName) },
            rows: rows.map { row in
                StrategyChartFragmentView.Row(
                    title: row.header, spokenTitle: row.title,
                    cells: dealers.map { advisor.chart.code(row, dealer: $0).tag })
            },
            highlightedRow: selection.flatMap { rows.firstIndex(of: $0.row) },
            highlightedColumn: selection.flatMap { dealers.firstIndex(of: $0.dealer) },
            onSelect: { row, column in
                selection = Selection(row: rows[row], dealer: dealers[column])
            }
        )
        return ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Picker("Hands", selection: $section) {
                    ForEach(StrategyChartSection.allCases, id: \.self) { section in
                        Text(section.title).tag(section)
                    }
                }
                .pickerStyle(.segmented)
                Text("Your hand on the left, the dealer's card on top. Tap a cell to see why.")
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textSecondary)
                grid
                StrategyChartLegend(grid.actions)
                Text(settings.rules.chartDescription)
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textSecondary)
            }
            .padding(Spacing.m)
        }
        .sheet(item: $selection) { selection in
            ChartCellSheet(
                lookup: StrategyChartLookup(advisor: advisor, row: selection.row, dealer: selection.dealer),
                rule: StrategyRule(chart: advisor.chart, row: selection.row, dealer: selection.dealer))
        }
    }
}

extension StrategyChartSection {
    fileprivate var title: String {
        switch self {
        case .hard: String(localized: "Hard", comment: "Strategy chart tab: hard hands")
        case .soft: String(localized: "Soft", comment: "Strategy chart tab: soft hands")
        case .pairs: String(localized: "Pairs", comment: "Strategy chart tab: pairs")
        }
    }
}

extension RuleSet {
    /// The rules that change the chart, in one line.
    fileprivate var chartDescription: String {
        let rules = [
            String(localized: "\(decks) decks", comment: "A table rule, e.g. '6 decks'"),
            dealerHitsSoft17
                ? String(localized: "dealer hits soft 17", comment: "A table rule")
                : String(localized: "dealer stands on soft 17", comment: "A table rule"),
            doubleAfterSplit
                ? String(localized: "double after split", comment: "A table rule")
                : String(localized: "no double after split", comment: "A table rule"),
            surrender == .late
                ? String(localized: "late surrender", comment: "A table rule")
                : String(localized: "no surrender", comment: "A table rule"),
        ]
        return String(
            localized: "Your table: \(rules.formatted(.list(type: .and, width: .narrow))).",
            comment: "Under the strategy chart, e.g. 'Your table: 6 decks, dealer stands on soft 17, …'")
    }
}

#Preview("Hard hands") {
    NavigationStack {
        StrategyChartScreen()
    }
    .previewEnvironment()
}

#Preview("Pairs, dark") {
    NavigationStack {
        StrategyChartScreen(section: .pairs)
    }
    .previewEnvironment()
    .preferredColorScheme(.dark)
}

#Preview("No chart for these rules") {
    let settings = AppSettings.preview
    settings.rules.decks = 2
    return NavigationStack {
        StrategyChartScreen()
    }
    .environment(settings)
    .environment(TrainingStore.preview())
}
