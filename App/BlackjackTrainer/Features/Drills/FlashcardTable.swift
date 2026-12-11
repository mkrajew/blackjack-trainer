import BlackjackCore
import DesignSystem
import SwiftUI

/// The table of the flashcard drills: the dealer's up card at the top, the player's cards in the middle and, for
/// the deviations drill, the true count between them.
struct FlashcardTable: View {
    /// `nil` between questions.
    var dealerUpCard: Card?
    var cards: [Card]
    /// The hand's total in words, `nil` to hide it.
    var total: String?
    var trueCount: Int?
    /// Changes with every question, so the cards are dealt again.
    var questionNumber: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Spacing.s) {
            BoardZoneLabel(Text("Dealer", comment: "Board zone label above the dealer's cards"))
            HStack(spacing: 10) {
                if let dealerUpCard {
                    PlayingCardView(dealerUpCard, width: PlayingCardView.Width.dealer)
                        .dealt(order: 0, reduceMotion: reduceMotion)
                        .id("dealer-\(questionNumber)")
                    PlayingCardBack(width: PlayingCardView.Width.dealer)
                        .dealt(order: 1, reduceMotion: reduceMotion)
                        .id("hole-\(questionNumber)")
                }
            }
            .frame(height: PlayingCardView.Width.dealer * 1.4)
            Spacer(minLength: Spacing.xs)
            if let trueCount {
                TrueCountBadge(trueCount: trueCount)
                Spacer(minLength: Spacing.xs)
            }
            HStack(spacing: 10) {
                ForEach(Array(cards.enumerated()), id: \.offset) { order, card in
                    PlayingCardView(card)
                        .dealt(order: order + 2, reduceMotion: reduceMotion)
                        .id("player-\(questionNumber)-\(order)")
                }
            }
            .frame(height: PlayingCardView.Width.player * 1.4)
            if let total {
                Text(total)
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.onBoard)
            }
            BoardZoneLabel(Text("You", comment: "Board zone label under the player's cards"))
        }
        .padding(.top, Spacing.xl)
        .padding(.bottom, Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(Motion.animation(Motion.deal, reduceMotion: reduceMotion), value: questionNumber)
    }
}

/// "True count +3" on the board.
private struct TrueCountBadge: View {
    let trueCount: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Text("True count", comment: "Board badge label in the deviations drill")
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
            Text(trueCount, format: .signedCount)
                .textRole(.sheetTitle)
                .monospacedDigit()
                .foregroundStyle(Palette.onBoard)
                .contentTransition(.numericText(value: Double(trueCount)))
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.xs)
        .overlay {
            Capsule().strokeBorder(Palette.onBoardSecondary, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The header of a feedback panel after a wrong answer: the right one, and what the user chose.
struct WrongAnswerHeader: View {
    let title: Text
    /// `nil` when the time ran out.
    let chosen: Text?

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            VerdictIcon(correct: false)
            VStack(alignment: .leading, spacing: 2) {
                title
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.textPrimary)
                (chosen ?? Text("Time's up", comment: "Feedback when no answer came in time"))
                    .textRole(.secondary)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// A card dealt into a hand as the `order`-th card: the deal transition, delayed by the deal stagger.
    func dealt(order: Int, reduceMotion: Bool) -> some View {
        transition(.deal(reduceMotion: reduceMotion))
            .transaction { transaction in
                guard transaction.animation != nil, !reduceMotion else { return }
                transaction.animation = Motion.deal.delay(Motion.dealStagger * Double(order))
            }
    }
}
