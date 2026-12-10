import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 1's rules quiz: a question about the hand or round on the board, up to four choices under it. No time
/// limit. A wrong answer marks the right choice and waits for Continue.
struct RulesQuizDrillView: View {
    typealias Runner = DrillRunner<RulesQuizDrill>

    let runner: Runner
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .rulesQuiz,
            subtitle: subtitle,
            itemsSeen: { $0.history.count },
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: 0) {
                if let question {
                    ScrollView {
                        board(question)
                            .padding(.vertical, Spacing.l)
                            .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .id(runner.questionCount)
                    .transition(.opacity)
                    ChoicePanel {
                        ForEach(Array(question.options.enumerated()), id: \.offset) { _, option in
                            choice(option)
                        }
                        if isWrong {
                            Button(action: runner.continue) {
                                Text("Continue", comment: "Button that moves on after the feedback")
                            }
                            .buttonStyle(.primary)
                            .padding(.top, Spacing.xs)
                        }
                    }
                } else {
                    Spacer()
                }
            }
            .animation(Motion.animation(Motion.standard, reduceMotion: reduceMotion), value: runner.questionCount)
            .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: isWrong)
        }
        .correctFlash(trigger: runner.correctCount)
        .haptic(.correctAnswer, trigger: runner.correctCount)
        .haptic(.wrongAnswer, trigger: runner.wrongCount)
    }

    private var question: RulesQuizDrill.Question? {
        switch runner.phase {
        case .asking(let prompt): prompt.question
        case .answered(let answered): answered.prompt.question
        default: nil
        }
    }

    private var answered: Runner.Answered? {
        if case .answered(let answered) = runner.phase { answered } else { nil }
    }

    private var isWrong: Bool { answered.map { !$0.correct } ?? false }

    private func choice(_ option: RulesQuizDrill.Option) -> some View {
        let state = ChoiceButtonStyle.state(
            of: option, given: answered?.answer, right: answered?.result.feedback, answered: answered != nil)
        return Button {
            runner.answer(option)
        } label: {
            Text(option.title)
        }
        .buttonStyle(ChoiceButtonStyle(state: state))
        .disabled(answered != nil)
        .accessibilityValue(ChoiceButtonStyle.accessibilityValue(state))
    }

    @ViewBuilder
    private func board(_ question: RulesQuizDrill.Question) -> some View {
        VStack(spacing: Spacing.l) {
            Text(question.prompt)
                .textRole(.sheetTitle)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.onBoard)
                .padding(.horizontal, Spacing.m)
                .accessibilityAddTraits(.isHeader)
            switch question.situation {
            case .hand(let hand):
                HandRow(hand: hand)
            case .dealer(let hand):
                BoardZoneLabel(Text("Dealer", comment: "Board zone label above the dealer's cards"))
                HandRow(hand: hand, width: PlayingCardView.Width.dealer)
            case .actions(let hand, let handsOnSpot):
                HandRow(hand: hand)
                if handsOnSpot > 1 {
                    BoardZoneLabel(
                        Text("This hand comes from a split.", comment: "Rules quiz: the hand was split from a pair"))
                }
            case .round(let player, let dealer, _):
                BoardZoneLabel(Text("Dealer", comment: "Board zone label above the dealer's cards"))
                HandRow(hand: dealer, width: PlayingCardView.Width.dealer)
                HandRow(hand: player, width: PlayingCardView.Width.dealer)
                Group {
                    if player.isDoubled {
                        Text("You doubled", comment: "Rules quiz: the player doubled this hand")
                    } else if player.isSurrendered {
                        Text("You surrendered", comment: "Rules quiz: the player surrendered this hand")
                    } else {
                        Text("You", comment: "Board zone label under the player's cards")
                    }
                }
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
            }
        }
    }

    static func mistakes(_ history: [Runner.Answered]) -> [SessionMistake] {
        history.compactMap { answered in
            guard !answered.correct, let right = answered.result.feedback else { return nil }
            return SessionMistake(
                title: answered.prompt.question.prompt,
                detail: .answer(you: answered.answer?.title, right: right.title)
            )
        }
    }
}

/// A hand's cards side by side, overlapping when there are many.
private struct HandRow: View {
    let hand: Hand
    var width: CGFloat = PlayingCardView.Width.player

    var body: some View {
        HStack(spacing: hand.cards.count > 3 ? -width * 0.4 : 10) {
            ForEach(Array(hand.cards.enumerated()), id: \.offset) { _, card in
                PlayingCardView(card, width: width)
            }
        }
    }
}

extension RulesQuizDrill.Question {
    /// The question in words.
    var prompt: String {
        switch topic {
        case .hardTotal, .softTotal, .blackjack, .bust:
            String(localized: "What is this hand?", comment: "Rules quiz question about a hand's value")
        case .roundResult:
            String(
                localized: "You bet \(RulesQuizDrill.bet.formatted()). What do you win or lose?",
                comment: "Rules quiz question about a finished round, e.g. 'You bet 10. What do you win or lose?'")
        case .dealerAction:
            String(localized: "Does the dealer hit or stand?", comment: "Rules quiz question about the dealer")
        case .allowedAction:
            String(localized: "Which of these can you do now?", comment: "Rules quiz question about allowed actions")
        }
    }
}

extension RulesQuizDrill.Option {
    var title: String {
        switch self {
        case .value(.total(let total, let soft)):
            soft ? StrategyChart.Row.soft(total).title : StrategyChart.Row.hard(total).title
        case .value(.blackjack): String(localized: "Blackjack", comment: "Rules quiz answer: a natural 21")
        case .value(.bust): String(localized: "Bust", comment: "Rules quiz answer: over 21")
        case .net(let net) where net > 0:
            String(localized: "Win \(net.formatted())", comment: "Rules quiz answer: the player wins, e.g. 'Win 15'")
        case .net(let net) where net < 0:
            String(
                localized: "Lose \((-net).formatted())", comment: "Rules quiz answer: the player loses, e.g. 'Lose 10'")
        case .net:
            String(localized: "Push: nothing won or lost", comment: "Rules quiz answer: a tie")
        case .dealerHits(true): String(localized: "The dealer hits", comment: "Rules quiz answer")
        case .dealerHits(false): String(localized: "The dealer stands", comment: "Rules quiz answer")
        case .action(let action): action.title
        }
    }
}

#Preview("Rules quiz") {
    if case .rulesQuiz(let runner) = LiveDrill.preview(.rulesQuiz) {
        RulesQuizDrillView(runner: runner, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Rules quiz, every topic, dark") {
    if case .rulesQuiz(let runner) = LiveDrill.preview(.rulesQuiz, level: 4) {
        RulesQuizDrillView(runner: runner, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
