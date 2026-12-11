import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 3's betting: a true count, and chips to build the bet from the user's ramp (units only). At the first
/// level the ramp is shown; a wrong bet shows the ramp with the true count's step ringed.
struct BettingDrillView: View {
    typealias Runner = DrillRunner<BettingDrill>

    let runner: Runner
    let ramp: BetRamp
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .betting,
            subtitle: subtitle,
            itemsSeen: { $0.history.count },
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    VStack(spacing: Spacing.l) {
                        Spacer(minLength: Spacing.xs)
                        if let question {
                            BoardValue(
                                label: Text("True count", comment: "Board label in the chapter 3 drills"),
                                value: question.trueCount.formatted(.signedCount)
                            )
                            .id(runner.questionCount)
                            .transition(.opacity)
                            if question.showsRamp {
                                RampTable(ramp: ramp, onBoard: true)
                                    .padding(.horizontal, Spacing.m)
                            }
                        }
                        Text("How much do you bet?", comment: "Betting drill question")
                            .textRole(.rowTitle)
                            .foregroundStyle(Palette.onBoard)
                        Spacer(minLength: Spacing.xs)
                    }
                    .frame(maxWidth: .infinity)
                    if let wrong, let feedback = wrong.result.feedback {
                        BoardScrim()
                            .transition(.opacity)
                        FeedbackPanel { feedbackContent(wrong, feedback) }
                            .transition(.feedbackPanel(reduceMotion: reduceMotion))
                    }
                }
                ChipPicker(onBet: runner.answer)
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

    private var question: BettingDrill.Question? {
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

    private func feedbackContent(_ answered: Runner.Answered, _ feedback: BettingDrill.Feedback) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            BetFeedbackHeader(given: answered.answer, trueCount: feedback.trueCount, units: feedback.units)
            RampTable(ramp: ramp, highlight: feedback.trueCount)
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
                    localized: "True count \(feedback.trueCount.formatted(.signedCount))",
                    comment: "A betting mistake in the summary, e.g. 'True count +3'"),
                detail: .answer(you: answered.answer.map(unitsText), right: unitsText(feedback.units))
            )
        }
    }
}

/// The verdict on a bet.
struct BetFeedbackHeader: View {
    let given: Int?
    let trueCount: Int
    let units: Int

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            VerdictIcon(correct: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    "At \(trueCount.formatted(.signedCount)) your ramp bets \(unitsText(units))",
                    comment: "Betting feedback, e.g. 'At +3 your ramp bets 4 units'"
                )
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
                Group {
                    if let given {
                        Text("You bet \(unitsText(given))", comment: "Betting feedback, e.g. 'You bet 2 units'")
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

#Preview("Betting, ramp shown") {
    if case .betting(let runner, let ramp) = LiveDrill.preview(.betting) {
        BettingDrillView(runner: runner, ramp: ramp, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Betting, dark") {
    if case .betting(let runner, let ramp) = LiveDrill.preview(.betting, level: 3) {
        BettingDrillView(runner: runner, ramp: ramp, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
