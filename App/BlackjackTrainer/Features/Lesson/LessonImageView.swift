import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// A still illustration. Totals, chart cells and count values are read from the engine.
struct LessonImageView: View {
    let image: LessonImage

    var body: some View {
        switch image {
        case .cards(let cards, let showsTotal):
            LessonTable {
                LessonCardRow(cards: cards)
                if showsTotal {
                    HandTotalText(hand: Hand(cards))
                }
            }
        case .strategyChart(let rows):
            LessonChart.excerpt(rows)
        case .chartLegend:
            StrategyChartLegend(LessonChart.actions)
        case .countValues:
            CountValuesTable(system: .hiLo)
        }
    }
}

/// A piece of the drill board for cards to lie on.
struct LessonTable<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: Spacing.s) {
            content
        }
        .foregroundStyle(Palette.onBoard)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.s)
        .padding(.vertical, Spacing.m)
        .background(Palette.board, in: .rect(cornerRadius: Radius.l, style: .continuous))
    }
}

/// The card sizes of lessons.
enum LessonCardWidth {
    static let regular: CGFloat = 64
    /// For rows of more than four cards.
    static let small: CGFloat = 50
}

struct LessonCardRow: View {
    let cards: [Card]

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                PlayingCardView(card, width: cards.count > 4 ? LessonCardWidth.small : LessonCardWidth.regular)
            }
        }
    }
}

/// "Soft 17", "Hard 16", "Blackjack" or "Bust: 24".
struct HandTotalText: View {
    let hand: Hand

    var body: some View {
        text
            .textRole(.rowTitle)
            .monospacedDigit()
    }

    private var text: Text {
        if hand.isBlackjack { return Text("Blackjack") }
        if hand.isBusted { return Text("Bust: \(hand.total)") }
        return Text(hand.totalTitle)
    }
}

/// The basic strategy chart of the standard table, read for lessons.
private enum LessonChart {
    /// The chart ships with the package and is checked by its tests.
    static let chart = try! StrategyChart.builtIn(for: .standard)

    static func excerpt(_ rows: [StrategyChart.Row]) -> StrategyChartFragmentView {
        let columns = StrategyChart.dealerColumns
        return StrategyChartFragmentView(
            columns: columns.map { StrategyChartFragmentView.Column(title: $0.symbol, spokenTitle: $0.spokenName) },
            rows: rows.map { row in
                StrategyChartFragmentView.Row(
                    title: row.header,
                    spokenTitle: row.title,
                    cells: columns.map { chart.code(row, dealer: $0).tag }
                )
            }
        )
    }

    /// The letters this chart uses, for the legend.
    static var actions: [ActionTag.Action] {
        excerpt(StrategyChart.allRows).actions
    }
}

/// The ranks of a counting system grouped by their value, highest value first.
private struct CountValuesTable: View {
    let system: CountingSystem

    private var groups: [(value: Int, ranks: [Rank])] {
        // Hi-Lo's values are whole numbers.
        Dictionary(grouping: Rank.allCases) { Int(system.tag(for: $0)) }
            .map { (value: $0.key, ranks: $0.value.sorted()) }
            .sorted { $0.value > $1.value }
    }

    var body: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(groups, id: \.value) { group in
                HStack {
                    Text(verbatim: group.ranks.map(\.symbol).joined(separator: "  "))
                        .textRole(.rowTitle)
                    Spacer()
                    Text(group.value, format: .signedCount)
                        .textRole(.statValue)
                }
                .monospacedDigit()
                .padding(Spacing.m)
                .background(Palette.surface, in: .rect(cornerRadius: Radius.l, style: .continuous))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

#Preview("Figures") {
    ScrollView {
        VStack(spacing: Spacing.l) {
            LessonImageView(image: .cards([Card(.ace, .spades), Card(.six, .hearts)], showsTotal: true))
            LessonImageView(image: .strategyChart([.hard(16), .soft(18), .pair(.eight), .pair(.ten)]))
            LessonImageView(image: .chartLegend)
            LessonImageView(image: .countValues)
        }
        .padding(Spacing.l)
    }
    .background(Palette.background)
}
