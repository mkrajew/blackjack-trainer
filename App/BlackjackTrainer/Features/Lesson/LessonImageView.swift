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
            StrategyExcerpt(rows: rows)
        case .chartLegend:
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ForEach(ActionTag.Action.allCases, id: \.self) { action in
                    ActionTag.legend(action)
                }
            }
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

/// An engine card drawn by DesignSystem, which does not know the engine's types (D17).
struct LessonPlayingCard: View {
    static let width: CGFloat = 64
    /// For rows of more than four cards.
    static let smallWidth: CGFloat = 50

    let card: Card
    var isFaceUp = true
    var width = Self.width

    var body: some View {
        PlayingCardView(rank, of: suit, isFaceUp: isFaceUp, width: width)
    }

    private var rank: PlayingCardView.Rank {
        // Both enums number the ranks from two (2) to ace (14).
        PlayingCardView.Rank(rawValue: card.rank.rawValue)!
    }

    private var suit: PlayingCardView.Suit {
        switch card.suit {
        case .clubs: .clubs
        case .diamonds: .diamonds
        case .hearts: .hearts
        case .spades: .spades
        }
    }
}

struct LessonCardRow: View {
    let cards: [Card]

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                LessonPlayingCard(
                    card: card,
                    width: cards.count > 4 ? LessonPlayingCard.smallWidth : LessonPlayingCard.width
                )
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
        return hand.isSoft ? Text("Soft \(hand.total)") : Text("Hard \(hand.total)")
    }
}

/// A few rows of the basic strategy chart of the standard table.
private struct StrategyExcerpt: View {
    let rows: [StrategyChart.Row]

    /// The chart ships with the package and is checked by its tests.
    private static let chart = try! StrategyChart.builtIn(for: .standard)

    var body: some View {
        Grid(horizontalSpacing: 2, verticalSpacing: 2) {
            GridRow {
                Text("You")
                    .gridColumnAlignment(.leading)
                ForEach(StrategyChart.dealerColumns, id: \.self) { dealer in
                    Text(verbatim: label(for: dealer))
                }
            }
            .foregroundStyle(Palette.textSecondary)
            .accessibilityHidden(true)
            ForEach(rows, id: \.self) { row in
                GridRow {
                    name(of: row)
                        .fixedSize()
                        .padding(.trailing, Spacing.xxs)
                        .accessibilityHidden(true)
                    ForEach(StrategyChart.dealerColumns, id: \.self) { dealer in
                        cell(row, dealer)
                    }
                }
            }
        }
        .chartCellFont()
    }

    private func cell(_ row: StrategyChart.Row, _ dealer: Rank) -> some View {
        let action = tag(for: Self.chart.code(row, dealer: dealer))
        return Text(verbatim: action.letter)
            .foregroundStyle(colors(of: action).text)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(colors(of: action).fill, in: .rect(cornerRadius: Radius.xs, style: .continuous))
            .accessibilityLabel(
                Text("\(name(of: row)) against \(label(for: dealer)): \(action.meaning)"))
    }

    private func name(of row: StrategyChart.Row) -> Text {
        switch row {
        case .hard(let total): Text("Hard \(total)")
        case .soft(let total): Text("Soft \(total)")
        case .pair(let rank): Text(verbatim: "\(label(for: rank)),\(label(for: rank))")
        }
    }

    private func label(for rank: Rank) -> String {
        rank == .ten ? "10" : rank.code
    }

    /// The standard table allows doubling after a split and surrender, so "split if DAS" is a split and every
    /// surrender code is a surrender.
    private func tag(for code: StrategyChart.Code) -> ActionTag.Action {
        switch code {
        case .hit: .hit
        case .stand: .stand
        case .doubleOrHit: .double
        case .doubleOrStand: .doubleElseStand
        case .split, .splitIfDAS: .split
        case .surrenderOrHit, .surrenderOrStand, .surrenderOrSplit: .surrender
        }
    }

    private func colors(of action: ActionTag.Action) -> (fill: Color, text: Color) {
        switch action {
        case .hit: (Palette.hit, Palette.onHit)
        case .stand: (Palette.stand, Palette.onStand)
        case .double, .doubleElseStand: (Palette.double, Palette.onDouble)
        case .split: (Palette.split, Palette.onSplit)
        case .surrender: (Palette.surrender, Palette.onSurrender)
        }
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
                    Text(verbatim: group.ranks.map { $0 == .ten ? "10" : $0.code }.joined(separator: "  "))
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
