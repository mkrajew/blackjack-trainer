import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 2's deck countdown: the user flips one deck card by card against the clock, which runs from the first
/// card; then the count, or at the top levels the group of the card that was never shown.
struct DeckCountdownDrillView: View {
    typealias Runner = DrillRunner<DeckCountdownDrill>

    let runner: Runner
    let system: CountingSystem
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var level: DeckCountdownDrill.Level {
        DeckCountdownDrill.ladder[min(max(runner.level, 1), DeckCountdownDrill.ladder.count) - 1]
    }

    private var deckSize: Int { level.hidesCard ? Card.deck.count - 1 : Card.deck.count }

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .deckCountdown,
            subtitle: subtitle,
            itemsSeen: { $0.cardsShown },
            mistakes: { Self.mistakes($0, system: system) },
            onFinish: onFinish
        ) {
            VStack(spacing: Spacing.l) {
                Spacer()
                card
                Text(
                    "Card \(runner.cardsShown) of \(deckSize)",
                    comment: "Deck countdown: how far through the deck, e.g. 'Card 12 of 52'"
                )
                .textRole(.footnote)
                .monospacedDigit()
                .foregroundStyle(Palette.onBoardSecondary)
                .opacity(runner.cardsShown > 0 ? 1 : 0)
                Spacer()
                Button(action: runner.flip) {
                    if isLastCard {
                        Text("Done", comment: "Deck countdown: after the last card, goes to the question")
                    } else {
                        Text("Next card", comment: "Deck countdown: flips the next card")
                    }
                }
                .buttonStyle(.primary)
                .disabled(!isFlipping)
                .padding(.horizontal, Spacing.m)
                Text(
                    "The clock runs from the first card to your answer.",
                    comment: "Hint at the bottom of the deck countdown"
                )
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.l)
            }
            .padding(.bottom, Spacing.m)
            .frame(maxWidth: .infinity)
        }
        .haptic(.countCheck, trigger: runner.questionCount)
        .sheet(isPresented: .constant(sheet != nil)) {
            switch sheet {
            case .count(let state, let hiddenCard):
                CountCheckSheet(
                    title: Text("What's the running count?", comment: "Count check sheet title"),
                    state: state,
                    system: system,
                    hiddenCard: hiddenCard,
                    onSubmit: { runner.answer(.count(Double($0))) },
                    onContinue: runner.continue
                )
            case .group:
                HiddenCardGroupSheet(system: system) { runner.answer(.group($0)) }
            case nil:
                EmptyView()
            }
        }
    }

    private var isFlipping: Bool {
        if case .showing(_, duration: nil) = runner.phase { !runner.isPaused } else { false }
    }

    private var isLastCard: Bool { runner.cardsShown >= deckSize }

    @ViewBuilder private var card: some View {
        ZStack {
            if case .showing(let cards, _) = runner.phase, let card = cards.first {
                PlayingCardView(card, width: PlayingCardView.Width.countDrill)
                    .id(runner.showCount)
                    .transition(.countCard(width: PlayingCardView.Width.countDrill, reduceMotion: reduceMotion))
            } else if runner.cardsShown == 0 {
                PlayingCardBack(width: PlayingCardView.Width.countDrill)
            }
        }
        .frame(height: PlayingCardView.Width.countDrill * 1.4)
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .onTapGesture(perform: runner.flip)
        .accessibilityAction(named: Text("Next card", comment: "Deck countdown: flips the next card"), runner.flip)
        .animation(Motion.animation(Motion.countCard, reduceMotion: reduceMotion), value: runner.showCount)
    }

    private enum Sheet {
        case count(CountCheckSheet.State, hiddenCard: Card?)
        case group
    }

    private var sheet: Sheet? {
        switch runner.phase {
        case .asking(let prompt):
            return prompt.question == .hiddenCardGroup ? .group : .count(.asking, hiddenCard: nil)
        case .answered(let answered):
            guard let feedback = answered.result.feedback else { return nil }
            let time = answered.timedOut ? nil : answered.result.record.responseTime
            if answered.correct {
                return .count(.right(was: feedback.runningCount, time: time), hiddenCard: feedback.hiddenCard)
            }
            switch answered.answer {
            case .group(let group):
                return .count(
                    .wrongGroup(chosen: group.title, was: feedback.runningCount), hiddenCard: feedback.hiddenCard)
            case .count(let value):
                return .count(.wrong(said: value, was: feedback.runningCount), hiddenCard: feedback.hiddenCard)
            case nil:
                return .count(.wrong(said: nil, was: feedback.runningCount), hiddenCard: feedback.hiddenCard)
            }
        default:
            return nil
        }
    }

    static func mistakes(_ history: [Runner.Answered], system: CountingSystem) -> [SessionMistake] {
        history.compactMap { answered in
            guard !answered.correct, let feedback = answered.result.feedback else { return nil }
            switch answered.prompt.question {
            case .check(let cardsSeen):
                let said: Double? = if case .count(let value) = answered.answer { value } else { nil }
                return SessionMistake(
                    title: String(
                        localized: "Check after \(cardsSeen) cards", comment: "A deck countdown check in the summary"),
                    detail: .count(said: said, was: feedback.runningCount))
            case .runningCount:
                let said: Double? = if case .count(let value) = answered.answer { value } else { nil }
                return SessionMistake(
                    title: String(localized: "Count after the deck", comment: "The deck countdown's final count"),
                    detail: .count(said: said, was: feedback.runningCount))
            case .hiddenCardGroup:
                let said: String? = if case .group(let group) = answered.answer { group.title } else { nil }
                let right = feedback.hiddenCard.map {
                    DeckCountdownDrill.CardGroup(tag: system.tag(for: $0.rank)).title
                }
                return SessionMistake(
                    title: String(localized: "The hidden card", comment: "The deck countdown's hidden card question"),
                    detail: .answer(you: said, right: right ?? ""))
            }
        }
    }
}

/// The question at the top levels: which group was the card that was never shown?
private struct HiddenCardGroupSheet: View {
    let system: CountingSystem
    let onAnswer: (DeckCountdownDrill.CardGroup) -> Void

    @State private var height: CGFloat = 400

    var body: some View {
        VStack(spacing: Spacing.l) {
            VStack(spacing: Spacing.xs) {
                Text("Which card was hidden?", comment: "Deck countdown: question about the card that was never shown")
                    .textRole(.sheetTitle)
                    .accessibilityAddTraits(.isHeader)
                Text(
                    "A full deck counts to zero, so your count tells you.",
                    comment: "Deck countdown: hint for the hidden card question"
                )
                .textRole(.secondary)
                .foregroundStyle(Palette.textSecondary)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Palette.textPrimary)
            ForEach(DeckCountdownDrill.CardGroup.allCases, id: \.self) { group in
                Button {
                    onAnswer(group)
                } label: {
                    VStack(spacing: 2) {
                        Text(group.title)
                        if let ranks = system.ranks(in: group) {
                            Text(ranks)
                                .textRole(.footnote)
                                .foregroundStyle(Palette.textSecondary)
                        }
                    }
                }
                .buttonStyle(ChoiceButtonStyle(state: .idle))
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
        .interactiveDismissDisabled()
    }
}

extension CountingSystem {
    /// The ranks of a group as a range, e.g. "2–6", or `nil` when they are not one run.
    func ranks(in group: DeckCountdownDrill.CardGroup) -> String? {
        let ranks: [BlackjackCore.Rank] = [.two, .three, .four, .five, .six, .seven, .eight, .nine, .ten, .ace]
        let indices = ranks.indices.filter { DeckCountdownDrill.CardGroup(tag: tag(for: ranks[$0])) == group }
        guard let first = indices.first, let last = indices.last, indices.count == last - first + 1 else {
            return nil
        }
        if first == last { return ranks[first].symbol }
        return String(
            localized: "\(ranks[first].symbol)–\(ranks[last].symbol)", comment: "A range of card ranks, e.g. '2–6'")
    }
}

#Preview("Deck countdown") {
    if case .deckCountdown(let runner, let system) = LiveDrill.preview(.deckCountdown) {
        DeckCountdownDrillView(runner: runner, system: system, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Hidden card, dark") {
    if case .deckCountdown(let runner, let system) = LiveDrill.preview(.deckCountdown, level: 6) {
        DeckCountdownDrillView(runner: runner, system: system, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
