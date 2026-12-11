import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 3's chained flow (D20 A4): the running count when the user joins, one round of cards dealt one at a
/// time, then four answers: the running count (keypad), decks remaining (the tray), the true count (keypad) and the
/// bet (chips). Each later step shows the user's own earlier answers. A wrong step shows its part of the
/// calculation; a right bet shows the whole calculation in a toast.
struct CountToBetDrillView: View {
    typealias Runner = DrillRunner<CountToBetDrill>

    let runner: Runner
    let system: CountingSystem
    let decks: Int
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Cards of the round shown so far; one past the last once dealing is over.
    @State private var dealt = 0
    @State private var toast: ToastMessage?

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .countToBet,
            subtitle: subtitle,
            itemsSeen: Self.cardsSeen,
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    VStack(spacing: Spacing.m) {
                        Spacer(minLength: Spacing.xs)
                        if let question { board(question) }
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
                answerPanel
                    .id(runner.questionCount)
                    .disabled(answered != nil)
            }
            .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: wrong != nil)
            .animation(Motion.standard, value: runner.questionCount)
            .animation(Motion.standard, value: isDealing)
        }
        .toast($toast)
        .correctFlash(trigger: runner.correctCount)
        .haptic(.correctAnswer, trigger: runner.correctCount)
        .haptic(.wrongAnswer, trigger: runner.wrongCount - runner.timeoutCount)
        .task(id: runner.questionCount) { await deal() }
        .onChange(of: runner.correctCount) {
            guard case .answered(let answered) = runner.phase, case .bet = answered.prompt.question,
                let calculation = answered.result.feedback?.calculation, let bet = answered.answer
            else { return }
            toast = ToastMessage(
                String(
                    localized:
                        "\(formattedCount(calculation.runningCount)) ÷ \(formattedDecks(calculation.decksRemaining)) → \(calculation.trueCount.formatted(.signedCount)) → \(unitsText(Int(bet)))",
                    comment: "Toast after a right bet: the whole calculation, e.g. '+6 ÷ 3 → +2 → 2 units'"))
        }
    }

    // MARK: - State

    private var question: CountToBetDrill.Question? {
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

    private var isDealing: Bool {
        guard case .asking(let prompt) = runner.phase, case .runningCount(_, let cards, _) = prompt.question
        else { return false }
        return dealt <= cards.count
    }

    /// Shows the round's cards one at a time at the level's pace, holding while the drill is paused.
    private func deal() async {
        guard case .asking(let prompt) = runner.phase, case .runningCount(_, let cards, let pace) = prompt.question
        else { return }
        dealt = 0
        for index in 0...cards.count {
            while runner.isPaused {
                try? await Task.sleep(for: .milliseconds(200))
                if Task.isCancelled { return }
            }
            withAnimation(Motion.animation(Motion.countCard, reduceMotion: reduceMotion)) { dealt = index + 1 }
            if index < cards.count {
                do { try await Task.sleep(for: pace) } catch { return }
            }
        }
    }

    // MARK: - Board

    @ViewBuilder
    private func board(_ question: CountToBetDrill.Question) -> some View {
        switch question {
        case .runningCount(let start, let cards, _):
            BoardValue(
                label: Text("Running count when you joined", comment: "Count to bet: the count before the round"),
                value: formattedCount(start))
            ZStack {
                if dealt >= 1 && dealt <= cards.count {
                    PlayingCardView(cards[dealt - 1], width: PlayingCardView.Width.player)
                        .id(dealt)
                        .transition(.countCard(width: PlayingCardView.Width.player, reduceMotion: reduceMotion))
                } else if dealt > cards.count {
                    prompt(Text("What's the running count now?", comment: "Count to bet: running count step"))
                }
            }
            .frame(height: PlayingCardView.Width.player * 1.4)
            .accessibilityElement(children: .contain)
        case .decksRemaining(let tray):
            ShoeTrayView(tray: tray)
            prompt(Text("How many decks are left?", comment: "Count to bet: decks remaining step"))
        case .trueCount(let runningCount, let decks):
            HStack(spacing: Spacing.xl) {
                BoardValue(
                    label: Text("Your running count", comment: "Count to bet: the user's own running count"),
                    value: formattedCount(runningCount))
                BoardValue(
                    label: Text("Your decks", comment: "Count to bet: the user's own decks remaining"),
                    value: formattedDecks(decks))
            }
            prompt(Text("What's the true count?", comment: "True count drill question"))
        case .bet(let trueCount):
            BoardValue(
                label: Text("Your true count", comment: "Count to bet: the user's own true count"),
                value: trueCount.formatted(.signedCount))
            prompt(Text("How much do you bet?", comment: "Betting drill question"))
        }
    }

    private func prompt(_ text: Text) -> some View {
        text
            .textRole(.rowTitle)
            .foregroundStyle(Palette.onBoard)
            .multilineTextAlignment(.center)
    }

    @ViewBuilder private var answerPanel: some View {
        switch question {
        case .runningCount?:
            if isDealing {
                ChoicePanel {
                    Text("Count the cards as they come.", comment: "Count to bet: hint while the round is dealt")
                        .textRole(.secondary)
                        .foregroundStyle(Palette.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 60)
                }
            } else {
                KeypadPanel { runner.answer(Double($0)) }
            }
        case .decksRemaining?:
            ChoicePanel {
                DecksChoiceGrid(
                    decks: decks,
                    answered: answered.map { ($0.answer, $0.result.feedback?.answer ?? 0) },
                    onAnswer: runner.answer)
            }
        case .trueCount?:
            KeypadPanel { runner.answer(Double($0)) }
        case .bet?:
            ChipPicker { runner.answer(Double($0)) }
        case nil:
            Color.clear.frame(height: 1)
        }
    }

    // MARK: - Feedback

    @ViewBuilder
    private func feedbackContent(_ answered: Runner.Answered, _ feedback: CountToBetDrill.Feedback) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            switch answered.prompt.question {
            case .runningCount:
                TrueCountFeedbackHeader.count(given: answered.answer, was: feedback.answer)
                ReviewStrip(entries: feedback.review, startingCount: feedback.startingCount ?? 0, system: system)
            case .decksRemaining(let tray):
                DecksFeedbackHeader(
                    given: answered.answer,
                    feedback: .init(tray: tray))
            case .trueCount:
                TrueCountFeedbackHeader(given: answered.answer, trueCount: Int(feedback.answer))
                if let calculation = feedback.calculation { CalculationView(calculation: calculation) }
            case .bet(let trueCount):
                BetFeedbackHeader(
                    given: answered.answer.map { Int($0) }, trueCount: trueCount, units: Int(feedback.answer))
                if let calculation = feedback.calculation { CalculationView(calculation: calculation) }
            }
            Button(action: runner.continue) {
                Text("Continue", comment: "Button that moves on after the feedback")
            }
            .buttonStyle(.primary)
        }
    }

    static func cardsSeen(_ runner: Runner) -> Int {
        runner.history.reduce(0) { total, answered in
            if case .runningCount(_, let cards, _) = answered.prompt.question { total + cards.count } else { total }
        }
    }

    static func mistakes(_ history: [Runner.Answered]) -> [SessionMistake] {
        history.compactMap { answered in
            guard !answered.correct, let feedback = answered.result.feedback else { return nil }
            let detail: SessionMistake.Detail =
                switch feedback.step {
                case .runningCount, .trueCount: .count(said: answered.answer, was: feedback.answer)
                case .decksRemaining:
                    .answer(you: answered.answer.map(decksText), right: decksText(feedback.answer))
                case .bet:
                    .answer(you: answered.answer.map { unitsText(Int($0)) }, right: unitsText(Int(feedback.answer)))
                }
            return SessionMistake(title: feedback.step.title, detail: detail)
        }
    }
}

extension CountToBetDrill.Step {
    var title: String {
        switch self {
        case .runningCount: String(localized: "Running count", comment: "Count to bet step")
        case .decksRemaining: String(localized: "Decks remaining", comment: "Count to bet step")
        case .trueCount: String(localized: "True count", comment: "Count to bet step")
        case .bet: String(localized: "Bet", comment: "Count to bet step")
        }
    }
}

extension TrueCountFeedbackHeader {
    /// The verdict on a running count, in the same layout.
    static func count(given: Double?, was: Double) -> some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            VerdictIcon(correct: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    "The count was \(formattedCount(was))",
                    comment: "Count check: the right count, e.g. 'The count was +2'"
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

#Preview("Count to bet") {
    if case .countToBet(let runner, let system, let decks) = LiveDrill.preview(.countToBet) {
        CountToBetDrillView(runner: runner, system: system, decks: decks, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Count to bet, fast, dark") {
    if case .countToBet(let runner, let system, let decks) = LiveDrill.preview(.countToBet, level: 3) {
        CountToBetDrillView(runner: runner, system: system, decks: decks, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
