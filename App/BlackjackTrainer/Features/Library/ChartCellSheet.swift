import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// One chart cell explained: an example hand against the dealer's card, the play at the user's table and the rule
/// for the whole row. Everything comes from the engine (D4).
struct ChartCellSheet: View {
    let lookup: StrategyChartLookup
    let rule: StrategyRule

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    HStack(alignment: .top, spacing: Spacing.xl) {
                        hand(Text("Your hand"), cards: lookup.cards)
                        hand(Text("Dealer"), cards: [Card(lookup.dealer, .spades)])
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(lookup.action.title)
                            .font(.title.weight(.bold))
                            .foregroundStyle(Palette.textPrimary)
                        ActionTag.legend(lookup.code.tag)
                        if lookup.isFallback {
                            Text(fallbackSentence)
                                .font(.callout)
                                .foregroundStyle(Palette.textSecondary)
                        }
                    }
                    Divider()
                    Text(rule.sentence)
                        .font(.callout)
                        .foregroundStyle(Palette.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Spacing.m)
            }
            .navigationTitle(
                Text(
                    "\(lookup.row.title) against \(lookup.dealer.symbol)",
                    comment: "A flashcard mistake in the summary, e.g. 'Soft 17 against 3'")
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func hand(_ title: Text, cards: [Card]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            title
                .textRole(.footnote)
                .foregroundStyle(Palette.textSecondary)
            HStack(spacing: Spacing.xs) {
                ForEach(cards.indices, id: \.self) { index in
                    PlayingCardView(cards[index], width: 52)
                }
            }
        }
    }

    private var fallbackSentence: String {
        if lookup.code == .splitIfDAS {
            return String(
                localized: "Your table has no double after split, so \(lookup.action.verb) instead.",
                comment: "Chart cell detail, e.g. 'Your table has no double after split, so hit instead.'")
        }
        return String(
            localized: "Your table doesn't allow \(lookup.code.play.verb) here, so \(lookup.action.verb) instead.",
            comment: "Chart cell detail, e.g. 'Your table doesn't allow surrender here, so hit instead.'")
    }
}

#Preview("Soft 17 against 3") {
    ChartCellSheetPreview(row: .soft(17), dealer: .three, rules: .standard)
}

#Preview("No surrender, dark") {
    var rules = RuleSet.standard
    rules.surrender = .none
    return ChartCellSheetPreview(row: .hard(16), dealer: .ten, rules: rules)
        .preferredColorScheme(.dark)
}

private struct ChartCellSheetPreview: View {
    let row: StrategyChart.Row
    let dealer: Rank
    let rules: RuleSet

    var body: some View {
        if let advisor = try? StrategyAdvisor(rules: rules) {
            ChartCellSheet(
                lookup: StrategyChartLookup(advisor: advisor, row: row, dealer: dealer),
                rule: StrategyRule(chart: advisor.chart, row: row, dealer: dealer))
        }
    }
}
