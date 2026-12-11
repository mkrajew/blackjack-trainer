import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 4 flashcards: the chapter 1 table with the true count, and the answer pad or, for insurance, its two
/// buttons. A wrong answer raises the feedback panel with the rule: what basic strategy says and from which count
/// the play changes.
struct DeviationsDrillView: View {
    typealias Runner = DrillRunner<DeviationsDrill>

    let runner: Runner
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .deviations,
            subtitle: subtitle,
            itemsSeen: { $0.history.count },
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    FlashcardTable(
                        dealerUpCard: question?.dealerUpCard,
                        cards: question?.cards ?? [],
                        total: question.flatMap { $0.showsTotal ? $0.hand.totalTitle : nil },
                        trueCount: question?.trueCount,
                        questionNumber: runner.questionCount
                    )
                    if let wrong {
                        BoardScrim()
                            .transition(.opacity)
                        FeedbackPanel { feedback(wrong) }
                            .transition(.feedbackPanel(reduceMotion: reduceMotion))
                    }
                }
                pad
            }
        }
        .correctFlash(trigger: runner.correctCount)
        .haptic(.correctAnswer, trigger: runner.correctCount)
        .haptic(.wrongAnswer, trigger: runner.wrongCount - runner.timeoutCount)
        .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: wrong != nil)
    }

    private var question: DeviationsDrill.Question? {
        switch runner.phase {
        case .asking(let prompt): prompt.question
        case .answered(let answered): answered.prompt.question
        default: nil
        }
    }

    private var answered: Runner.Answered? {
        guard case .answered(let answered) = runner.phase, answered.result.feedback != nil else { return nil }
        return answered
    }

    private var wrong: Runner.Answered? {
        answered.flatMap { $0.correct ? nil : $0 }
    }

    // MARK: Answers

    @ViewBuilder private var pad: some View {
        if let question, question.isInsurance {
            InsurancePad(feedback: insuranceFeedback) { takes in
                runner.answer(.insurance(takes))
            }
        } else {
            AnswerPad(feedback: padFeedback, unavailable: unavailable) { answer in
                runner.answer(.play(PlayerAction(answer)))
            }
        }
    }

    /// A hand of three cards can only hit or stand.
    private var unavailable: Set<AnswerPad.Answer> {
        guard let question, question.cards.count > 2 else { return [] }
        return [.double, .split, .surrender]
    }

    private var padFeedback: AnswerPad.Feedback {
        guard let answered, case .play(let right) = answered.result.feedback?.answer else { return .none }
        if answered.correct { return .correct(right.answer) }
        return .wrong(chosen: answered.answer?.action?.answer, correct: right.answer)
    }

    private var insuranceFeedback: InsurancePad.Feedback {
        guard let answered, case .insurance(let right) = answered.result.feedback?.answer else { return .none }
        return answered.correct ? .correct(right) : .wrong(timedOut: answered.answer == nil, correct: right)
    }

    // MARK: Feedback

    @ViewBuilder
    private func feedback(_ answered: Runner.Answered) -> some View {
        if let feedback = answered.result.feedback {
            WrongAnswerHeader(title: Text(feedback.answer.verdict), chosen: answered.answer.map { Text($0.chosen) })
            Text(feedback.sentence)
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
            let detail: SessionMistake.Detail
            if case .play(let right) = feedback.answer {
                detail = .plays(you: answered.answer?.action, right: right)
            } else {
                detail = .answer(you: answered.answer?.short, right: feedback.answer.short)
            }
            return SessionMistake(title: question.situation.title(trueCount: question.trueCount), detail: detail)
        }
    }
}

extension DeviationsDrill.Answer {
    /// The play, `nil` for an insurance answer.
    var action: PlayerAction? {
        if case .play(let action) = self { action } else { nil }
    }

    /// The answer in a word or two.
    var short: String {
        switch self {
        case .play(let action): action.title
        case .insurance(true): String(localized: "Take insurance", comment: "Deviations answer")
        case .insurance(false): String(localized: "No insurance", comment: "Deviations answer")
        }
    }

    /// The feedback title when this is the right answer.
    var verdict: String {
        switch self {
        case .play(let action):
            String(
                localized: "The right play is \(action.title)",
                comment: "Feedback panel title, e.g. 'The right play is Double'")
        case .insurance(true):
            String(localized: "Take the insurance", comment: "Feedback panel title")
        case .insurance(false):
            String(localized: "Don't take insurance", comment: "Feedback panel title")
        }
    }

    /// The feedback line about what the user answered.
    var chosen: String {
        switch self {
        case .play(let action):
            String(localized: "You chose \(action.title)", comment: "Feedback panel, e.g. 'You chose Stand'")
        case .insurance(true):
            String(localized: "You took insurance", comment: "Feedback panel")
        case .insurance(false):
            String(localized: "You declined insurance", comment: "Feedback panel")
        }
    }
}

extension DeviationsDrill.Feedback {
    /// The rule behind the answer, e.g. "Basic strategy says Hit, but at TC ≥ 0 you Stand."
    var sentence: String {
        let border = formattedCount(Double(index))
        let count = formattedCount(Double(trueCount))
        guard case .play(let basicPlay) = basic, case .play(let departurePlay) = departure else {
            return isDeviation
                ? String(
                    localized: "Basic strategy never takes insurance, but at TC ≥ \(border) you take it.",
                    comment: "Deviation feedback; the argument is a true count, e.g. '+3'")
                : String(
                    localized: "At TC \(count) don't take insurance. You take it only at TC ≥ \(border).",
                    comment: "Deviation feedback; both arguments are true counts")
        }
        switch (isDeviation, departureSide) {
        case (true, .atOrAbove):
            return String(
                localized: "Basic strategy says \(basicPlay.title), but at TC ≥ \(border) you \(departurePlay.title).",
                comment: "Deviation feedback, e.g. 'Basic strategy says Hit, but at TC ≥ 0 you Stand.'")
        case (true, .below):
            return String(
                localized: "Basic strategy says \(basicPlay.title), but at TC < \(border) you \(departurePlay.title).",
                comment: "Deviation feedback, e.g. 'Basic strategy says Stand, but at TC < 0 you Hit.'")
        case (false, .atOrAbove):
            return String(
                localized:
                    "At TC \(count) follow basic strategy: \(basicPlay.title). You \(departurePlay.title) only at TC ≥ \(border).",
                comment: "Deviation feedback, e.g. 'At TC −1 follow basic strategy: Hit. You Stand only at TC ≥ 0.'")
        case (false, .below):
            return String(
                localized:
                    "At TC \(count) follow basic strategy: \(basicPlay.title). You \(departurePlay.title) only at TC < \(border).",
                comment: "Deviation feedback, e.g. 'At TC +1 follow basic strategy: Stand. You Hit only at TC < 0.'")
        }
    }
}

extension DeviationSituation {
    /// The hand without a count: "Hard 16 against 10", "Insurance".
    var name: String {
        guard let row = subject.row else {
            return String(localized: "Insurance", comment: "The insurance decision, in a list of mistakes")
        }
        return String(
            localized: "\(row.title) against \(subject.dealer.symbol)",
            comment: "A flashcard mistake in the summary, e.g. 'Soft 17 against 3'")
    }

    /// The situation in one line: "Hard 16 against 10 at TC +1".
    func title(trueCount: Int) -> String {
        let count = formattedCount(Double(trueCount))
        guard let row = subject.row else {
            return String(localized: "Insurance at TC \(count)", comment: "A deviation mistake in the summary")
        }
        return String(
            localized: "\(row.title) against \(subject.dealer.symbol) at TC \(count)",
            comment: "A deviation mistake in the summary, e.g. 'Hard 16 against 10 at TC +1'")
    }
}

extension DeviationSituation.Group {
    var title: String {
        switch self {
        case .keyPlays: String(localized: "Key plays", comment: "Deviation group")
        case .doublesAndTwelves: String(localized: "Doubles and twelves", comment: "Deviation group")
        case .remaining: String(localized: "More of the Illustrious 18", comment: "Deviation group")
        case .surrender: String(localized: "Fab 4 surrenders", comment: "Deviation group")
        }
    }
}

#Preview("Deviations") {
    if case .deviations(let runner) = LiveDrill.preview(.deviations) {
        DeviationsDrillView(runner: runner, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Deviations, hidden total, dark") {
    if case .deviations(let runner) = LiveDrill.preview(.deviations, level: 4) {
        DeviationsDrillView(runner: runner, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
