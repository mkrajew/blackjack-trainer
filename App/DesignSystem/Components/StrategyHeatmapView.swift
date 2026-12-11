import SwiftUI

/// The strategy chart coloured by how often each cell is answered wrong (docs/DESIGN.md, Mistake heatmap): the
/// Stats tab's strategy heatmap.
///
/// It has the chart fragment's grid, headers and letters (``StrategyChartFragmentView``), so it reads as the same
/// chart; the fills are the heat ramp instead of the action tints. The letter is always shown. A cell reads as
/// "Hard 16 against 10: stand, 3 of 10 wrong" in VoiceOver.
public struct StrategyHeatmapView: View {
    /// How often a cell is answered wrong; the app maps the engine's levels to these (D17).
    public nonisolated enum Heat: CaseIterable, Hashable, Sendable {
        case untrained, none, low, medium, high

        /// The legend's words for the level.
        public var title: String {
            switch self {
            case .untrained:
                String(
                    localized: "Not practised", bundle: #bundle,
                    comment: "Strategy heatmap legend: a hand never asked in the flashcards")
            case .none:
                String(
                    localized: "Always right", bundle: #bundle,
                    comment: "Strategy heatmap legend: a hand never answered wrong")
            case .low:
                String(
                    localized: "Rarely wrong", bundle: #bundle,
                    comment: "Strategy heatmap legend: a hand answered wrong now and then")
            case .medium:
                String(
                    localized: "Sometimes wrong", bundle: #bundle,
                    comment: "Strategy heatmap legend: a hand answered wrong fairly often")
            case .high:
                String(
                    localized: "Often wrong", bundle: #bundle,
                    comment: "Strategy heatmap legend: a hand answered wrong most often")
            }
        }

        var fill: Color {
            switch self {
            case .untrained: Palette.background
            case .none: Palette.surface
            case .low: Palette.heatLow
            case .medium: Palette.heatMedium
            case .high: Palette.heatHigh
            }
        }

        var text: Color {
            switch self {
            case .untrained: Palette.textSecondary
            case .none: Palette.textPrimary
            case .low: Palette.onHeatLow
            case .medium: Palette.onHeatMedium
            case .high: Palette.onHeatHigh
            }
        }
    }

    public nonisolated struct Cell: Hashable, Sendable {
        public var action: ActionTag.Action
        public var heat: Heat
        /// Answers that count for the heat.
        public var answers: Int
        /// Of those, wrong or too late.
        public var mistakes: Int

        public init(action: ActionTag.Action, heat: Heat, answers: Int, mistakes: Int) {
            self.action = action
            self.heat = heat
            self.answers = answers
            self.mistakes = mistakes
        }
    }

    public nonisolated struct Row: Hashable, Sendable {
        /// The row header, e.g. "A,6" or "16".
        public var title: String
        /// What VoiceOver reads for the row, e.g. "Soft 17".
        public var spokenTitle: String
        public var cells: [Cell]

        public init(title: String, spokenTitle: String, cells: [Cell]) {
            self.title = title
            self.spokenTitle = spokenTitle
            self.cells = cells
        }
    }

    let columns: [StrategyChartFragmentView.Column]
    let rows: [Row]

    public init(columns: [StrategyChartFragmentView.Column], rows: [Row]) {
        self.columns = columns
        self.rows = rows
    }

    /// The actions that appear in the chart, in legend order, for the action legend under it.
    public var actions: [ActionTag.Action] {
        let used = Set(rows.flatMap { $0.cells.map(\.action) })
        return ActionTag.Action.allCases.filter(used.contains)
    }

    public var body: some View {
        Grid(horizontalSpacing: 3, verticalSpacing: 3) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(columns.indices, id: \.self) { index in
                    header(columns[index].title)
                }
            }
            .accessibilityHidden(true)
            ForEach(rows.indices, id: \.self) { rowIndex in
                let row = rows[rowIndex]
                GridRow {
                    header(row.title)
                        .gridColumnAlignment(.trailing)
                        .padding(.trailing, Spacing.xxs)
                        .accessibilityHidden(true)
                    ForEach(row.cells.indices, id: \.self) { columnIndex in
                        cell(row.cells[columnIndex])
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(accessibilityLabel(row: row, column: columnIndex))
                    }
                }
            }
        }
        .chartCellFont()
        .accessibilityElement(children: .contain)
    }

    private func header(_ title: String) -> some View {
        Text(verbatim: title)
            .foregroundStyle(Palette.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private func cell(_ cell: Cell) -> some View {
        StrategyHeatmapSwatch(heat: cell.heat) {
            Text(verbatim: cell.action.letter)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, minHeight: 26)
    }

    private func accessibilityLabel(row: Row, column: Int) -> Text {
        let cell = row.cells[column]
        let situation = row.spokenTitle
        let dealer = columns[column].spokenTitle
        let action = cell.action.meaning
        if cell.answers == 0 {
            return Text(
                "\(situation) against \(dealer): \(action), not practised yet", bundle: #bundle,
                comment:
                    "VoiceOver label of a strategy heatmap cell never asked, e.g. 'Hard 16 against 10: stand, not practised yet'"
            )
        }
        return Text(
            "\(situation) against \(dealer): \(action), \(cell.mistakes) of \(cell.answers) wrong",
            bundle: #bundle,
            comment: "VoiceOver label of a strategy heatmap cell, e.g. 'Hard 16 against 10: stand, 3 of 10 wrong'")
    }
}

/// A heat-coloured rounded square, for a heatmap cell or a legend swatch.
struct StrategyHeatmapSwatch<Content: View>: View {
    let heat: StrategyHeatmapView.Heat
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.xs, style: .continuous)
        content
            .foregroundStyle(heat.text)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(heat.fill, in: shape)
            .overlay {
                if heat == .untrained {
                    shape.strokeBorder(Palette.separator, lineWidth: 1)
                }
            }
    }
}

/// The heat legend under the heatmap: a swatch and the words for each level.
public struct StrategyHeatmapLegend: View {
    public init() {}

    public var body: some View {
        FlowLayout(spacing: Spacing.s) {
            ForEach(StrategyHeatmapView.Heat.allCases, id: \.self) { heat in
                HStack(spacing: Spacing.xxs) {
                    StrategyHeatmapSwatch(heat: heat) { EmptyView() }
                        .frame(width: 16, height: 16)
                    Text(heat.title)
                        .foregroundStyle(Palette.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .textRole(.footnote)
    }
}

extension StrategyHeatmapView {
    /// Hard 12 to 16 against every dealer card, with a few hands answered wrong.
    static let sample: StrategyHeatmapView = {
        let codes: [[ActionTag.Action]] = [
            [.hit, .hit, .stand, .stand, .stand, .hit, .hit, .hit, .hit, .hit],
            [.stand, .stand, .stand, .stand, .stand, .hit, .hit, .hit, .hit, .hit],
            [.stand, .stand, .stand, .stand, .stand, .hit, .hit, .hit, .hit, .hit],
            [.stand, .stand, .stand, .stand, .stand, .hit, .hit, .hit, .surrenderElseHit, .hit],
            [
                .stand, .stand, .stand, .stand, .stand, .hit, .hit, .surrenderElseHit, .surrenderElseHit,
                .surrenderElseHit,
            ],
        ]
        let mistakes: [[Int?]] = [
            [5, 4, 2, 0, 0, 0, 0, nil, nil, 0],
            [1, 0, 0, 0, 0, 0, 0, 0, nil, nil],
            [0, 0, 0, 1, 0, 0, 0, 0, 0, nil],
            [0, 0, 0, 0, 0, 0, 1, 2, 3, 0],
            [0, 0, 0, 0, 0, 0, 0, 4, 6, 7],
        ]
        func heat(_ mistakes: Int?) -> Heat {
            guard let mistakes else { return .untrained }
            return switch Double(mistakes) / 10 {
            case 0: .none
            case ..<0.15: .low
            case ..<0.35: .medium
            default: .high
            }
        }
        let rows = (12...16).enumerated().map { index, total in
            Row(
                title: "\(total)", spokenTitle: "Hard \(total)",
                cells: zip(codes[index], mistakes[index]).map { action, wrong in
                    Cell(action: action, heat: heat(wrong), answers: wrong == nil ? 0 : 10, mistakes: wrong ?? 0)
                })
        }
        return StrategyHeatmapView(
            columns: ["2", "3", "4", "5", "6", "7", "8", "9", "10", "A"].map {
                StrategyChartFragmentView.Column(title: $0, spokenTitle: $0)
            },
            rows: rows
        )
    }()
}

#Preview("Heatmap") {
    VStack(alignment: .leading, spacing: Spacing.m) {
        StrategyHeatmapView.sample
        StrategyHeatmapLegend()
        StrategyChartLegend(StrategyHeatmapView.sample.actions)
    }
    .padding(Spacing.m)
    .background(Palette.background)
}

#Preview("Heatmap, dark, large text") {
    VStack(alignment: .leading, spacing: Spacing.m) {
        StrategyHeatmapView.sample
        StrategyHeatmapLegend()
    }
    .padding(Spacing.m)
    .background(Palette.background)
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.xxxLarge)
}
