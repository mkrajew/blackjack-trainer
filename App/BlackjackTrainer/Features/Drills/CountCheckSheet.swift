import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// The count check (docs/DESIGN.md, Count check sheet): the keypad while asking; after a wrong answer the right
/// count, what the user said, and Review for the strip of cards since the last check.
struct CountCheckSheet: View {
    enum State: Equatable {
        case asking
        /// `said` is `nil` when the time ran out.
        case wrong(said: Double?, was: Double)
        /// A wrong group for the deck countdown's hidden card.
        case wrongGroup(chosen: String, was: Double)
        /// The deck countdown also tells a right answer, with the time it took.
        case right(was: Double, time: Duration?)
    }

    let title: Text
    let state: State
    var review: [RunningCountDrill.ReviewEntry] = []
    var startingCount: Double = 0
    var system: CountingSystem = .hiLo
    /// A card that was never shown, revealed with the answer.
    var hiddenCard: Card?
    let onSubmit: (Int) -> Void
    let onContinue: () -> Void

    @SwiftUI.State private var entry = CountEntry()
    @SwiftUI.State private var isReviewing = false
    @SwiftUI.State private var height: CGFloat = 520

    var body: some View {
        VStack(spacing: Spacing.l) {
            switch state {
            case .asking:
                title
                    .textRole(.sheetTitle)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                CountKeypad(entry: $entry, onSubmit: onSubmit)
            case .wrong(let said, let was):
                result(correct: false, was: was) {
                    if let said {
                        Text(
                            "You said \(formattedCount(said))",
                            comment: "Count check: the user's wrong count, e.g. 'You said +1'")
                    } else {
                        Text("Time's up", comment: "Feedback when no answer came in time")
                    }
                }
            case .wrongGroup(let chosen, let was):
                result(correct: false, was: was) {
                    Text(
                        "You chose \(chosen)",
                        comment: "Deck countdown: the group the user chose, e.g. 'You chose High'")
                }
            case .right(let was, let time):
                result(correct: true, was: was) {
                    if let time {
                        Text(
                            "In \(formattedSeconds(time)) s",
                            comment: "Deck countdown: how long the user took, e.g. 'In 28.4 s'")
                    }
                }
            }
        }
        .padding(.horizontal, Spacing.m)
        .padding(.top, Spacing.xl)
        .padding(.bottom, Spacing.m)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { newHeight in
            height = newHeight
        }
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.hidden)
        .interactiveDismissDisabled()
        .haptic(.wrongAnswer, trigger: state) { _, new in
            switch new {
            case .wrong, .wrongGroup: true
            default: false
            }
        }
        .haptic(.correctCount, trigger: state) { _, new in
            if case .right = new { true } else { false }
        }
    }

    private func result(correct: Bool, was: Double, @ViewBuilder detail: () -> some View) -> some View {
        VStack(spacing: Spacing.s) {
            VerdictIcon(correct: correct)
            Group {
                if correct {
                    Text(
                        "Right, the count is \(formattedCount(was))",
                        comment: "Count check: a right count, e.g. 'Right, the count is +2'")
                } else {
                    Text(
                        "The count was \(formattedCount(was))",
                        comment: "Count check: the right count, e.g. 'The count was +2'")
                }
            }
            .textRole(.statValue)
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.textPrimary)
            .accessibilityAddTraits(.isHeader)
            detail()
                .textRole(.secondary)
                .foregroundStyle(Palette.textSecondary)
            if let hiddenCard {
                HiddenCardReveal(card: hiddenCard, system: system)
            }
            if isReviewing {
                ReviewStrip(entries: review, startingCount: startingCount, system: system)
            }
            if !review.isEmpty && !isReviewing && !correct {
                Button {
                    withAnimation(Motion.standard) { isReviewing = true }
                } label: {
                    Label {
                        Text("Review", comment: "Button that shows every card since the last count check")
                    } icon: {
                        Image(systemName: "list.bullet")
                    }
                }
                .buttonStyle(.secondary)
                .padding(.top, Spacing.s)
            }
            Button(action: onContinue) {
                Text("Continue", comment: "Button that moves on after the feedback")
            }
            .buttonStyle(.primary)
            .padding(.top, isReviewing || review.isEmpty || correct ? Spacing.s : 0)
        }
    }
}

/// Every card since the last check with its tag and the running count after it, so the user sees where they
/// slipped. Shown only after the answer: during the drill the count is never on screen.
struct ReviewStrip: View {
    let entries: [RunningCountDrill.ReviewEntry]
    let startingCount: Double
    let system: CountingSystem

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(
                "Started at \(formattedCount(startingCount))", comment: "Review strip: the count before its first card"
            )
            .textRole(.footnote)
            .foregroundStyle(Palette.textSecondary)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: Spacing.xs) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                        VStack(spacing: Spacing.xxs) {
                            PlayingCardView(entry.card, width: PlayingCardView.Width.review)
                            Text(formattedCount(entry.tag))
                                .textRole(.caption)
                                .foregroundStyle(Palette.textSecondary)
                            Text(formattedCount(entry.runningCount))
                                .textRole(.secondary)
                                .fontWeight(.bold)
                                .foregroundStyle(Palette.textPrimary)
                        }
                        .monospacedDigit()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(
                            Text(
                                "\(entry.card.rank.spokenName) of \(PlayingCardView.Suit(entry.card.suit).name), counts \(formattedCount(entry.tag)), count \(formattedCount(entry.runningCount))",
                                comment: "VoiceOver for a review strip card, e.g. 'Five of hearts, counts +1, count +3'"
                            ))
                    }
                }
                .padding(.vertical, Spacing.xxs)
            }
            .scrollIndicators(.hidden)
            if let legend = system.legend {
                Text(legend)
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
    }
}

/// The card taken out unseen at the top deck countdown levels, revealed with the answer.
private struct HiddenCardReveal: View {
    let card: Card
    let system: CountingSystem

    var body: some View {
        HStack(spacing: Spacing.s) {
            PlayingCardView(card, width: PlayingCardView.Width.review)
            Group {
                switch DeckCountdownDrill.CardGroup(tag: system.tag(for: card.rank)) {
                case .low: Text("The hidden card was a low card", comment: "Deck countdown: the hidden card's group")
                case .neutral:
                    Text("The hidden card was a neutral card", comment: "Deck countdown: the hidden card's group")
                case .high: Text("The hidden card was a high card", comment: "Deck countdown: the hidden card's group")
                }
            }
            .textRole(.secondary)
            .foregroundStyle(Palette.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }
}

extension CountingSystem {
    /// The tags in one line, e.g. "2–6 count +1, 7–9 count 0, 10–A count −1", grouped by runs of ranks.
    var legend: String? {
        let ranks: [BlackjackCore.Rank] = [.two, .three, .four, .five, .six, .seven, .eight, .nine, .ten, .ace]
        var groups: [(first: BlackjackCore.Rank, last: BlackjackCore.Rank, tag: Double)] = []
        for rank in ranks {
            let tag = tag(for: rank)
            if let last = groups.last, last.tag == tag {
                groups[groups.count - 1].last = rank
            } else {
                groups.append((rank, rank, tag))
            }
        }
        let parts = groups.map { group in
            let ranks =
                group.first == group.last
                ? group.first.symbol
                : String(
                    localized: "\(group.first.symbol)–\(group.last.symbol)",
                    comment: "A range of card ranks, e.g. '2–6'")
            return String(
                localized: "\(ranks) count \(formattedCount(group.tag))",
                comment: "Counting legend part, e.g. '2–6 count +1'")
        }
        return parts.formatted(.list(type: .and))
    }
}

extension DeckCountdownDrill.CardGroup {
    var title: String {
        switch self {
        case .low: String(localized: "Low", comment: "Card group: cards that raise the count")
        case .neutral: String(localized: "Neutral", comment: "Card group: cards that do not change the count")
        case .high: String(localized: "High", comment: "Card group: cards that lower the count")
        }
    }
}

#Preview("Asking") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            CountCheckSheet(
                title: Text(verbatim: "What's the running count?"), state: .asking, onSubmit: { _ in },
                onContinue: {})
        }
}

#Preview("Wrong, with review") {
    let cards = ["5h", "Ks", "2d", "9c", "4h", "As", "6d"].map { Card(code: $0)! }
    var count = 0.0
    let review = cards.map { card in
        count += CountingSystem.hiLo.tag(for: card.rank)
        return RunningCountDrill.ReviewEntry(
            card: card, tag: CountingSystem.hiLo.tag(for: card.rank), runningCount: count)
    }
    Color.clear
        .sheet(isPresented: .constant(true)) {
            CountCheckSheet(
                title: Text(verbatim: "What's the running count?"), state: .wrong(said: 1, was: 2),
                review: review, onSubmit: { _ in }, onContinue: {})
        }
}
