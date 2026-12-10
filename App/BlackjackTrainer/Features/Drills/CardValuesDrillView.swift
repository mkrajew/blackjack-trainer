import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 2's card values: one card at a time against the clock, a button per tag of the counting system
/// (+1, 0, −1 in Hi-Lo). A wrong answer shows the card's value and the system's legend, then waits for Continue.
struct CardValuesDrillView: View {
    typealias Runner = DrillRunner<CardValuesDrill>

    let runner: Runner
    let system: CountingSystem
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .hiLoValues,
            subtitle: subtitle,
            itemsSeen: { $0.history.count },
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    VStack {
                        Spacer()
                        card
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    if let wrong, let feedback = wrong.result.feedback {
                        BoardScrim()
                            .transition(.opacity)
                        FeedbackPanel { feedbackContent(wrong, tag: feedback.tag) }
                            .transition(.feedbackPanel(reduceMotion: reduceMotion))
                    }
                }
                ChoicePanel {
                    HStack(spacing: Spacing.xs) {
                        ForEach(system.distinctTags, id: \.self) { tag in
                            choice(tag)
                        }
                    }
                }
            }
            .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: wrong != nil)
        }
        .correctFlash(trigger: runner.correctCount)
        .haptic(.correctAnswer, trigger: runner.correctCount)
        .haptic(.wrongAnswer, trigger: runner.wrongCount - runner.timeoutCount)
    }

    private var question: CardValuesDrill.Question? {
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

    @ViewBuilder private var card: some View {
        ZStack {
            if let question {
                PlayingCardView(question.card, width: PlayingCardView.Width.countDrill)
                    .id(runner.questionCount)
                    .transition(.countCard(width: PlayingCardView.Width.countDrill, reduceMotion: reduceMotion))
            }
        }
        .frame(height: PlayingCardView.Width.countDrill * 1.4)
        .animation(Motion.animation(Motion.countCard, reduceMotion: reduceMotion), value: runner.questionCount)
    }

    private func choice(_ tag: Double) -> some View {
        let state = ChoiceButtonStyle.state(
            of: tag, given: answered?.answer, right: answered?.result.feedback?.tag, answered: answered != nil)
        return Button {
            runner.answer(tag)
        } label: {
            Text(formattedCount(tag))
                .font(.title2.weight(.semibold))
                .monospacedDigit()
        }
        .buttonStyle(ChoiceButtonStyle(state: state, minHeight: 60))
        .disabled(answered != nil)
        .accessibilityValue(ChoiceButtonStyle.accessibilityValue(state))
    }

    private func feedbackContent(_ answered: Runner.Answered, tag: Double) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(alignment: .top, spacing: Spacing.s) {
                VerdictIcon(correct: false)
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        "\(answered.prompt.question.card.rank.spokenName) counts \(formattedCount(tag))",
                        comment: "Card values feedback, e.g. 'Seven counts 0'"
                    )
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.textPrimary)
                    Group {
                        if let given = answered.answer {
                            Text(
                                "You said \(formattedCount(given))", comment: "Card values feedback, e.g. 'You said +1'"
                            )
                        } else {
                            Text("Time's up", comment: "Feedback when no answer came in time")
                        }
                    }
                    .textRole(.secondary)
                    .foregroundStyle(Palette.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            if let legend = system.legend {
                Text(legend)
                    .textRole(.callout)
                    .foregroundStyle(Palette.textPrimary)
            }
            Button(action: runner.continue) {
                Text("Continue", comment: "Button that moves on after the feedback")
            }
            .buttonStyle(.primary)
        }
    }

    static func mistakes(_ history: [Runner.Answered]) -> [SessionMistake] {
        history.compactMap { answered in
            guard !answered.correct, let feedback = answered.result.feedback else { return nil }
            let rank = answered.prompt.question.card.rank
            return SessionMistake(
                title: rank.spokenName,
                detail: .count(said: answered.answer, was: feedback.tag)
            )
        }
    }
}

extension CountingSystem {
    /// The system's distinct tags, highest first: the answer buttons.
    var distinctTags: [Double] {
        Set(BlackjackCore.Rank.allCases.map(tag(for:))).sorted(by: >)
    }
}

#Preview("Card values") {
    if case .hiLoValues(let runner, let system) = LiveDrill.preview(.hiLoValues) {
        CardValuesDrillView(runner: runner, system: system, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Card values, fast, dark") {
    if case .hiLoValues(let runner, let system) = LiveDrill.preview(.hiLoValues, level: 5) {
        CardValuesDrillView(runner: runner, system: system, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
