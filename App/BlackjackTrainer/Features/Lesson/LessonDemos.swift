import BlackjackCore
import DesignSystem
import SwiftUI

/// Add cards to a hand and watch the engine's total turn soft or hard, or bust.
struct HandValueDemo: View {
    /// Enough to bust almost any hand, and what fits across the table.
    private static let maxCards = 7
    private static let ranks: [Rank] = [
        .ace, .two, .three, .four, .five, .six, .seven, .eight, .nine, .ten, .jack, .queen, .king,
    ]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hand = Hand()

    private var isFull: Bool { hand.isBusted || hand.cards.count == Self.maxCards }

    var body: some View {
        VStack(spacing: Spacing.s) {
            LessonTable {
                cards
                    .frame(height: LessonPlayingCard.smallWidth * 1.4)
                if hand.cards.isEmpty {
                    Text("Tap a card to add it")
                        .textRole(.rowTitle)
                } else {
                    HandTotalText(hand: hand)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.xs), count: 5)) {
                ForEach(Self.ranks, id: \.self) { rank in
                    Button {
                        add(rank)
                    } label: {
                        Text(verbatim: rank == .ten ? "10" : rank.code)
                    }
                    .buttonStyle(.secondary)
                    .disabled(isFull)
                    .accessibilityLabel(Text("Add \(rank == .ten ? "10" : rank.code)"))
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            Button("Clear") {
                withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { hand = Hand() }
            }
            .buttonStyle(.textLink)
            .disabled(hand.cards.isEmpty)
        }
    }

    /// Overlaps the cards once they no longer fit side by side.
    private var cards: some View {
        HStack(spacing: hand.cards.count > 4 ? -Spacing.l : Spacing.xs) {
            ForEach(Array(hand.cards.enumerated()), id: \.offset) { _, card in
                LessonPlayingCard(card: card, width: LessonPlayingCard.smallWidth)
                    .transition(.deal(reduceMotion: reduceMotion))
            }
        }
    }

    private func add(_ rank: Rank) {
        // The suit does not change a total; taking them in turn keeps the cards apart.
        let suit = Suit.allCases[hand.cards.count % Suit.allCases.count]
        withAnimation(Motion.animation(Motion.deal, reduceMotion: reduceMotion)) {
            hand.add(Card(rank, suit))
        }
    }
}

/// Turn the cards of a shuffled deck one at a time; the strip shows the latest ones with their Hi-Lo values and
/// the engine keeps the running count.
struct RunningCountDemo: View {
    private static let stripLength = 5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var deck = Self.shuffled()
    @State private var seen = 0

    private var counter: Counter {
        var counter = Counter(system: .hiLo, decks: 1)
        counter.count(deck.prefix(seen))
        return counter
    }

    private var count: String { Int(counter.runningCount).formatted(.signedCount) }

    var body: some View {
        VStack(spacing: Spacing.s) {
            LessonTable {
                strip
                Text("Running count: \(count)")
                    .textRole(.sheetTitle)
                    .monospacedDigit()
                Text("\(seen) of \(deck.count) cards")
                    .textRole(.footnote)
                    .foregroundStyle(Palette.onBoardSecondary)
                    .monospacedDigit()
            }
            Button("Next card") {
                withAnimation(Motion.animation(Motion.countCard, reduceMotion: reduceMotion)) { seen += 1 }
                AccessibilityNotification.Announcement(announcement).post()
            }
            .buttonStyle(.secondary)
            .disabled(seen == deck.count)
            Button("Start over") {
                deck = Self.shuffled()
                seen = 0
            }
            .buttonStyle(.textLink)
            .disabled(seen == 0)
        }
    }

    private var strip: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(max(0, seen - Self.stripLength)..<max(seen, Self.stripLength), id: \.self) { position in
                VStack(spacing: Spacing.xxs) {
                    if position < seen {
                        LessonPlayingCard(card: deck[position], width: LessonPlayingCard.smallWidth)
                        Text(tag(at: position), format: .signedCount)
                            .textRole(.rowTitle)
                            .monospacedDigit()
                    } else {
                        // An empty place keeps the strip's size before five cards are out.
                        RoundedRectangle(
                            cornerRadius: Radius.card(width: LessonPlayingCard.smallWidth), style: .continuous
                        )
                        .strokeBorder(Palette.onBoardSecondary, style: StrokeStyle(lineWidth: 1, dash: [4]))
                        .frame(width: LessonPlayingCard.smallWidth, height: LessonPlayingCard.smallWidth * 1.4)
                        .accessibilityHidden(true)
                        Text(verbatim: " ")
                            .textRole(.rowTitle)
                    }
                }
                .transition(.opacity)
            }
        }
    }

    private var announcement: String {
        String(localized: "Running count: \(count)")
    }

    private func tag(at position: Int) -> Int {
        Int(CountingSystem.hiLo.tag(for: deck[position].rank))
    }

    private static func shuffled() -> [Card] {
        var generator = SeededGenerator.random()
        var deck = Card.deck
        deck.reproducibleShuffle(using: &generator)
        return deck
    }
}

#Preview("Hand value") {
    ScrollView { HandValueDemo().padding(Spacing.l) }
        .background(Palette.background)
}

#Preview("Running count") {
    ScrollView { RunningCountDemo().padding(Spacing.l) }
        .background(Palette.background)
}
