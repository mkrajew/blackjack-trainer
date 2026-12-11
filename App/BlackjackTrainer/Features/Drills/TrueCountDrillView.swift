import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 3's true count: the running count and the decks remaining (a number, or the discard tray at higher
/// levels), and the keypad. A wrong answer shows the division and the rounding down (D16).
struct TrueCountDrillView: View {
    typealias Runner = DrillRunner<TrueCountDrill>

    let runner: Runner
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .trueCount,
            subtitle: subtitle,
            itemsSeen: { $0.history.count },
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    VStack(spacing: Spacing.m) {
                        Spacer(minLength: Spacing.xs)
                        if let question {
                            QuestionBoard(question: question)
                                .id(runner.questionCount)
                                .transition(.opacity)
                        }
                        Spacer(minLength: Spacing.xs)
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
                KeypadPanel { runner.answer(Double($0)) }
                    .id(runner.questionCount)
                    .disabled(answered != nil)
            }
            .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: wrong != nil)
            .animation(Motion.standard, value: runner.questionCount)
        }
        .correctFlash(trigger: runner.correctCount)
        .haptic(.correctAnswer, trigger: runner.correctCount)
        .haptic(.wrongAnswer, trigger: runner.wrongCount - runner.timeoutCount)
    }

    private var question: TrueCountDrill.Question? {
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

    private func feedbackContent(_ answered: Runner.Answered, _ calculation: TrueCountCalculation) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            TrueCountFeedbackHeader(given: answered.answer, trueCount: calculation.trueCount)
            CalculationView(calculation: calculation)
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
                    localized:
                        "\(formattedCount(feedback.runningCount)) with \(decksText(feedback.decksRemaining)) left",
                    comment: "A true count mistake in the summary, e.g. '+5 with 2.5 decks left'"),
                detail: .count(said: answered.answer, was: Double(feedback.trueCount))
            )
        }
    }

    /// The running count, the decks (number or tray) and the question.
    private struct QuestionBoard: View {
        let question: TrueCountDrill.Question

        var body: some View {
            VStack(spacing: Spacing.m) {
                switch question.decks {
                case .given(let decks):
                    HStack(spacing: Spacing.xl) {
                        BoardValue(
                            label: Text("Running count", comment: "Board label in the chapter 3 drills"),
                            value: formattedCount(question.runningCount))
                        BoardValue(
                            label: Text("Decks remaining", comment: "Board label in the chapter 3 drills"),
                            value: formattedDecks(decks))
                    }
                case .tray(let tray, let marks):
                    BoardValue(
                        label: Text("Running count", comment: "Board label in the chapter 3 drills"),
                        value: formattedCount(question.runningCount))
                    ShoeTrayView(tray: tray, showsMarks: marks)
                }
                Text("What's the true count?", comment: "True count drill question")
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.onBoard)
            }
        }
    }
}

/// The verdict on a true count.
struct TrueCountFeedbackHeader: View {
    let given: Double?
    let trueCount: Int

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            VerdictIcon(correct: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    "The true count is \(trueCount.formatted(.signedCount))",
                    comment: "True count feedback, e.g. 'The true count is +2'"
                )
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
                Group {
                    if let given {
                        Text("You said \(formattedCount(given))", comment: "Count feedback, e.g. 'You said +3'")
                    } else {
                        Text("Time's up", comment: "Feedback when no answer came in time")
                    }
                }
                .textRole(.secondary)
                .foregroundStyle(Palette.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("True count, given decks") {
    if case .trueCount(let runner) = LiveDrill.preview(.trueCount, level: 2) {
        TrueCountDrillView(runner: runner, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("True count, tray, dark") {
    if case .trueCount(let runner) = LiveDrill.preview(.trueCount, level: 4) {
        TrueCountDrillView(runner: runner, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
