import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 1 flashcards: the dealer's up card at the top, the player's two cards in the middle, the answer pad at
/// the bottom. A wrong answer raises the feedback panel with the chart fragment, its legend and the row's rule.
struct StrategyFlashcardsDrillView: View {
    typealias Runner = DrillRunner<StrategyFlashcardsDrill>

    let runner: Runner
    let chart: StrategyChart
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .strategyFlashcards,
            subtitle: subtitle,
            itemsSeen: { $0.history.count },
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    table
                    if let wrong {
                        BoardScrim()
                            .transition(.opacity)
                        FeedbackPanel { feedback(wrong) }
                            .transition(.feedbackPanel(reduceMotion: reduceMotion))
                    }
                }
                AnswerPad(feedback: padFeedback) { answer in
                    runner.answer(PlayerAction(answer))
                }
            }
        }
        .correctFlash(trigger: runner.correctCount)
        .haptic(.correctAnswer, trigger: runner.correctCount)
        .haptic(.wrongAnswer, trigger: runner.wrongCount - runner.timeoutCount)
        .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: wrong != nil)
    }

    // MARK: Table

    private var question: StrategyFlashcardsDrill.Question? {
        switch runner.phase {
        case .asking(let prompt): prompt.question
        case .answered(let answered): answered.prompt.question
        default: nil
        }
    }

    private var table: some View {
        VStack(spacing: Spacing.s) {
            BoardZoneLabel(Text("Dealer", comment: "Board zone label above the dealer's cards"))
            HStack(spacing: 10) {
                if let question {
                    PlayingCardView(question.dealerUpCard, width: PlayingCardView.Width.dealer)
                        .dealt(order: 0, reduceMotion: reduceMotion)
                        .id("dealer-\(runner.questionCount)")
                    PlayingCardBack(width: PlayingCardView.Width.dealer)
                        .dealt(order: 1, reduceMotion: reduceMotion)
                        .id("hole-\(runner.questionCount)")
                }
            }
            .frame(height: PlayingCardView.Width.dealer * 1.4)
            Spacer(minLength: Spacing.l)
            HStack(spacing: 10) {
                if let question {
                    ForEach(Array(question.cards.enumerated()), id: \.offset) { order, card in
                        PlayingCardView(card)
                            .dealt(order: order + 2, reduceMotion: reduceMotion)
                            .id("player-\(runner.questionCount)-\(order)")
                    }
                }
            }
            .frame(height: PlayingCardView.Width.player * 1.4)
            if let question, question.showsTotal {
                Text(question.hand.totalTitle)
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.onBoard)
            }
            BoardZoneLabel(Text("You", comment: "Board zone label under the player's cards"))
        }
        .padding(.top, Spacing.xl)
        .padding(.bottom, Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(Motion.animation(Motion.deal, reduceMotion: reduceMotion), value: runner.questionCount)
    }

    // MARK: Feedback

    private var wrong: Runner.Answered? {
        guard case .answered(let answered) = runner.phase, !answered.correct, answered.result.feedback != nil
        else { return nil }
        return answered
    }

    private var padFeedback: AnswerPad.Feedback {
        guard case .answered(let answered) = runner.phase, let feedback = answered.result.feedback else {
            return .none
        }
        if answered.correct { return .correct(feedback.action.answer) }
        return .wrong(chosen: answered.answer?.answer, correct: feedback.action.answer)
    }

    @ViewBuilder
    private func feedback(_ answered: Runner.Answered) -> some View {
        if let feedback = answered.result.feedback {
            let question = answered.prompt.question
            HStack(alignment: .top, spacing: Spacing.s) {
                VerdictIcon(correct: false)
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        "The right play is \(feedback.action.title)",
                        comment: "Feedback panel title, e.g. 'The right play is Double'"
                    )
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.textPrimary)
                    Group {
                        if let chosen = answered.answer {
                            Text("You chose \(chosen.title)", comment: "Feedback panel, e.g. 'You chose Stand'")
                        } else {
                            Text("Time's up", comment: "Feedback when no answer came in time")
                        }
                    }
                    .textRole(.secondary)
                    .foregroundStyle(Palette.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            let fragment = StrategyChartFragmentView(
                StrategyChartFragment(chart: chart, row: feedback.row, dealer: question.dealerUpCard.rank))
            fragment
            StrategyChartLegend(fragment.actions)
            Text(StrategyRule(chart: chart, row: feedback.row, dealer: question.dealerUpCard.rank).sentence)
                .textRole(.callout)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: runner.continue) {
                Text("Continue", comment: "Button that moves on after the feedback")
            }
            .buttonStyle(.primary)
        }
    }

    static func mistakes(_ history: [Runner.Answered]) -> [SessionMistake] {
        history.compactMap { answered in
            guard !answered.correct, let feedback = answered.result.feedback else { return nil }
            let question = answered.prompt.question
            return SessionMistake(
                title: String(
                    localized: "\(feedback.row.title) against \(question.dealerUpCard.rank.symbol)",
                    comment: "A flashcard mistake in the summary, e.g. 'Soft 17 against 3'"),
                detail: .plays(you: answered.answer, right: feedback.action)
            )
        }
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

#Preview("Flashcards") {
    if case .strategyFlashcards(let runner, let chart) = LiveDrill.preview(.strategyFlashcards) {
        StrategyFlashcardsDrillView(runner: runner, chart: chart, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Flashcards, hidden total, dark") {
    if case .strategyFlashcards(let runner, let chart) = LiveDrill.preview(.strategyFlashcards, level: 4) {
        StrategyFlashcardsDrillView(runner: runner, chart: chart, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
