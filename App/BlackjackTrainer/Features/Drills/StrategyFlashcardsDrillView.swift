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
        FlashcardTable(
            dealerUpCard: question?.dealerUpCard,
            cards: question?.cards ?? [],
            total: question.flatMap { $0.showsTotal ? $0.hand.totalTitle : nil },
            questionNumber: runner.questionCount
        )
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
            WrongAnswerHeader(
                title: Text(
                    "The right play is \(feedback.action.title)",
                    comment: "Feedback panel title, e.g. 'The right play is Double'"),
                chosen: answered.answer.map {
                    Text("You chose \($0.title)", comment: "Feedback panel, e.g. 'You chose Stand'")
                })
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
