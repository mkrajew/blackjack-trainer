import SwiftUI

/// Rows of the basic strategy chart. The feedback panel shows a few with one cell highlighted after a wrong
/// flashcard answer (docs/DESIGN.md, Feedback panel); lessons show them without a highlight; the Library shows a
/// whole part of the chart with cells to tap.
///
/// Cells show the plain chart letters in the action tints (D17: the app maps the engine's chart codes to
/// ``ActionTag/Action``). The highlighted cell is bold and scaled 1.12 with a 2 pt `background` gap and a 2 pt
/// `textPrimary` ring; its row and column headers are bold `textPrimary`, the others `textSecondary`. A cell reads
/// as "Soft 17 against 5: double" in VoiceOver.
public struct StrategyChartFragmentView: View {
    public nonisolated struct Row: Hashable, Sendable {
        /// The row header, e.g. "A,6" or "16".
        public var title: String
        /// What VoiceOver reads for the row, e.g. "Soft 17".
        public var spokenTitle: String
        public var cells: [ActionTag.Action]

        public init(title: String, spokenTitle: String, cells: [ActionTag.Action]) {
            self.title = title
            self.spokenTitle = spokenTitle
            self.cells = cells
        }
    }

    public nonisolated struct Column: Hashable, Sendable {
        /// The column header, e.g. "A".
        public var title: String
        /// What VoiceOver reads for the column, e.g. "Ace".
        public var spokenTitle: String

        public init(title: String, spokenTitle: String) {
            self.title = title
            self.spokenTitle = spokenTitle
        }
    }

    let columns: [Column]
    let rows: [Row]
    let highlightedRow: Int?
    let highlightedColumn: Int?
    let onSelect: ((_ row: Int, _ column: Int) -> Void)?

    /// - Parameters:
    ///   - highlightedRow: Index in `rows` of the hand's row.
    ///   - highlightedColumn: Index in `columns` of the dealer's card.
    ///   - onSelect: Makes every cell a button, 44 pt tall, that reports its row and column indices.
    public init(
        columns: [Column], rows: [Row], highlightedRow: Int? = nil, highlightedColumn: Int? = nil,
        onSelect: ((_ row: Int, _ column: Int) -> Void)? = nil
    ) {
        self.columns = columns
        self.rows = rows
        self.highlightedRow = highlightedRow
        self.highlightedColumn = highlightedColumn
        self.onSelect = onSelect
    }

    /// The actions that appear in the fragment, in legend order, for the legend under it.
    public var actions: [ActionTag.Action] {
        let used = Set(rows.flatMap(\.cells))
        return ActionTag.Action.allCases.filter(used.contains)
    }

    public var body: some View {
        Grid(horizontalSpacing: 3, verticalSpacing: 3) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(columns.indices, id: \.self) { index in
                    header(columns[index].title, isHighlighted: index == highlightedColumn)
                }
            }
            .accessibilityHidden(true)
            ForEach(rows.indices, id: \.self) { rowIndex in
                let row = rows[rowIndex]
                GridRow {
                    header(row.title, isHighlighted: rowIndex == highlightedRow)
                        .gridColumnAlignment(.trailing)
                        .padding(.trailing, Spacing.xxs)
                        .accessibilityHidden(true)
                    ForEach(row.cells.indices, id: \.self) { columnIndex in
                        let content = cell(
                            row.cells[columnIndex],
                            isHighlighted: rowIndex == highlightedRow && columnIndex == highlightedColumn
                        )
                        if let onSelect {
                            Button {
                                onSelect(rowIndex, columnIndex)
                            } label: {
                                content
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(accessibilityLabel(row: row, column: columnIndex))
                        } else {
                            content
                                .accessibilityLabel(accessibilityLabel(row: row, column: columnIndex))
                        }
                    }
                }
            }
        }
        .chartCellFont()
        .accessibilityElement(children: .contain)
    }

    private func header(_ title: String, isHighlighted: Bool) -> some View {
        Text(verbatim: title)
            .fontWeight(isHighlighted ? .bold : .semibold)
            .foregroundStyle(isHighlighted ? Palette.textPrimary : Palette.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private func cell(_ action: ActionTag.Action, isHighlighted: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.xs, style: .continuous)
        return Text(verbatim: action.letter)
            .fontWeight(isHighlighted ? .heavy : .semibold)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(action.text)
            .frame(maxWidth: .infinity, minHeight: onSelect == nil ? 26 : HitTarget.minimum)
            .background(action.fill, in: shape)
            .overlay {
                if isHighlighted {
                    shape
                        .inset(by: -2)
                        .strokeBorder(Palette.background, lineWidth: 2)
                        .overlay { shape.inset(by: -4).strokeBorder(Palette.textPrimary, lineWidth: 2) }
                }
            }
            .scaleEffect(isHighlighted ? 1.12 : 1)
            .zIndex(isHighlighted ? 1 : 0)
            .accessibilityAddTraits(isHighlighted ? .isSelected : [])
    }

    private func accessibilityLabel(row: Row, column: Int) -> Text {
        let action = row.cells[column].meaning
        return Text(
            "\(row.spokenTitle) against \(columns[column].spokenTitle): \(action)", bundle: #bundle,
            comment: "VoiceOver label of a strategy chart cell, e.g. 'Soft 17 against 5: double, else hit'")
    }
}

/// The legend under a chart fragment: one tag per action it shows.
public struct StrategyChartLegend: View {
    let actions: [ActionTag.Action]

    public init(_ actions: [ActionTag.Action]) {
        self.actions = actions
    }

    public var body: some View {
        FlowLayout(spacing: Spacing.xs) {
            ForEach(actions, id: \.self) { action in
                ActionTag.legend(action)
            }
        }
    }
}

/// Lays out views in rows, wrapping to the next row when one is full.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Line {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Line] {
        var lines: [Line] = []
        var line = Line()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = line.indices.isEmpty ? size.width : line.width + spacing + size.width
            if needed > width, !line.indices.isEmpty {
                lines.append(line)
                line = Line()
            }
            line.width = line.indices.isEmpty ? size.width : line.width + spacing + size.width
            line.height = max(line.height, size.height)
            line.indices.append(index)
        }
        if !line.indices.isEmpty { lines.append(line) }
        return lines
    }
}

extension StrategyChartFragmentView {
    /// Soft 16–18 against every dealer card for 6 decks, S17, DAS, late surrender, soft 17 against 3 highlighted.
    static let sample = StrategyChartFragmentView(
        columns: ["2", "3", "4", "5", "6", "7", "8", "9", "10", "A"].map { Column(title: $0, spokenTitle: $0) },
        rows: [
            Row(
                title: "A,5", spokenTitle: "Soft 16",
                cells: [.hit, .hit, .double, .double, .double, .hit, .hit, .hit, .hit, .hit]),
            Row(
                title: "A,6", spokenTitle: "Soft 17",
                cells: [.hit, .double, .double, .double, .double, .hit, .hit, .hit, .hit, .hit]),
            Row(
                title: "A,7", spokenTitle: "Soft 18",
                cells: [
                    .stand, .doubleElseStand, .doubleElseStand, .doubleElseStand, .doubleElseStand, .stand, .stand,
                    .hit, .hit, .hit,
                ]),
        ],
        highlightedRow: 1,
        highlightedColumn: 1
    )
}

#Preview("Chart fragment") {
    VStack(alignment: .leading, spacing: Spacing.m) {
        StrategyChartFragmentView.sample
        StrategyChartLegend(StrategyChartFragmentView.sample.actions)
    }
    .padding(Spacing.m)
    .background(Palette.background)
}

#Preview("Chart fragment, dark, large text") {
    VStack(alignment: .leading, spacing: Spacing.m) {
        StrategyChartFragmentView.sample
        StrategyChartLegend(StrategyChartFragmentView.sample.actions)
    }
    .padding(Spacing.m)
    .background(Palette.background)
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.xxxLarge)
}
