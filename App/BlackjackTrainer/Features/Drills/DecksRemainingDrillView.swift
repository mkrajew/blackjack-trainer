import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 3's decks remaining: the shoe and the discard tray, and a choice of decks in half-deck steps. A wrong
/// answer shows how many cards were left and how that rounds to the nearest half deck.
struct DecksRemainingDrillView: View {
    typealias Runner = DrillRunner<DecksRemainingDrill>

    let runner: Runner
    let decks: Int
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .decksRemaining,
            subtitle: subtitle,
            itemsSeen: { $0.history.count },
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    VStack(spacing: Spacing.l) {
                        Spacer(minLength: Spacing.s)
                        if let question {
                            ShoeTrayView(tray: question.tray, showsMarks: question.showsMarks)
                                .id(runner.questionCount)
                                .transition(.opacity)
                        }
                        Text("How many decks are left in the shoe?", comment: "Decks remaining drill question")
                            .textRole(.rowTitle)
                            .foregroundStyle(Palette.onBoard)
                            .multilineTextAlignment(.center)
                        Spacer(minLength: Spacing.s)
                    }
                    .padding(.horizontal, Spacing.m)
                    .frame(maxWidth: .infinity)
                    if let wrong, let feedback = wrong.result.feedback {
                        BoardScrim()
                            .transition(.opacity)
                        FeedbackPanel { feedbackContent(wrong, feedback) }
                            .transition(.feedbackPanel(reduceMotion: reduceMotion))
                    }
                }
                ChoicePanel {
                    DecksChoiceGrid(
                        decks: decks,
                        answered: answered.map { ($0.answer, $0.result.feedback?.decksRemaining ?? 0) },
                        onAnswer: runner.answer)
                }
            }
            .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: wrong != nil)
            .animation(Motion.standard, value: runner.questionCount)
        }
        .correctFlash(trigger: runner.correctCount)
        .haptic(.correctAnswer, trigger: runner.correctCount)
        .haptic(.wrongAnswer, trigger: runner.wrongCount - runner.timeoutCount)
    }

    private var question: DecksRemainingDrill.Question? {
        switch runner.phase {
        case .asking(let prompt): prompt.question
        case .answered(let answered): answered.prompt.question
        default: nil
        }
    }

    private var answered: Runner.Answered? {
        if case .answered(let answered) = runner.phase { answered } else { nil }
    }

    private var wrong: Runner.Answered? {
        answered.flatMap { $0.correct ? nil : $0 }
    }

    private func feedbackContent(_ answered: Runner.Answered, _ feedback: DecksRemainingDrill.Feedback) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            DecksFeedbackHeader(given: answered.answer, feedback: feedback)
            Button(action: runner.continue) {
                Text("Continue", comment: "Button that moves on after the feedback")
            }
            .buttonStyle(.primary)
        }
    }

    static func mistakes(_ history: [Runner.Answered]) -> [SessionMistake] {
        history.compactMap { answered in
            guard !answered.correct, let feedback = answered.result.feedback else { return nil }
            return SessionMistake(
                title: String(
                    localized: "Discard tray with \(feedback.cardsDealt) cards",
                    comment: "A decks remaining mistake in the summary, e.g. 'Discard tray with 120 cards'"),
                detail: .answer(you: answered.answer.map(decksText), right: decksText(feedback.decksRemaining))
            )
        }
    }
}

/// The verdict on decks remaining and how the cards left round to half decks.
struct DecksFeedbackHeader: View {
    let given: Double?
    let feedback: DecksRemainingDrill.Feedback

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            VerdictIcon(correct: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    "\(decksText(feedback.decksRemaining)) remaining",
                    comment: "Decks remaining feedback, e.g. '3.5 decks remaining'"
                )
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
                Group {
                    if let given {
                        Text("You said \(decksText(given))", comment: "Decks feedback, e.g. 'You said 3 decks'")
                    } else {
                        Text("Time's up", comment: "Feedback when no answer came in time")
                    }
                }
                .textRole(.secondary)
                .foregroundStyle(Palette.textSecondary)
                Text(
                    "\(feedback.cardsRemaining) cards left are \((Double(feedback.cardsRemaining) / 52).formatted(.number.precision(.fractionLength(2)))) decks; to the nearest half deck, \(formattedDecks(feedback.decksRemaining)).",
                    comment: "Decks feedback, e.g. '178 cards left are 3.42 decks; to the nearest half deck, 3.5.'"
                )
                .textRole(.callout)
                .foregroundStyle(Palette.textPrimary)
                .padding(.top, Spacing.xs)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Decks remaining") {
    if case .decksRemaining(let runner, let decks) = LiveDrill.preview(.decksRemaining) {
        DecksRemainingDrillView(runner: runner, decks: decks, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Decks remaining, no marks, dark") {
    if case .decksRemaining(let runner, let decks) = LiveDrill.preview(.decksRemaining, level: 4) {
        DecksRemainingDrillView(runner: runner, decks: decks, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
