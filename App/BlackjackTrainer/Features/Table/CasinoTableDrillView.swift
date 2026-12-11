import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 5's casino table (D22): the table dealt card by card, the chips for the bet, the answer pad for the
/// user's plays, the insurance buttons and the count keypad sheet for the checks.
///
/// When mistakes are told follows the level: at once with the feedback panel, after the round in a panel over the
/// settled table, or only in the session summary. Every card, count and right answer comes from the engine.
struct CasinoTableDrillView: View {
    typealias Runner = DrillRunner<CasinoTableDrill>

    let runner: Runner
    let ramp: BetRamp
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rightAnswers = 0
    @State private var wrongAnswers = 0

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .casinoTable,
            subtitle: subtitle ?? defaultSubtitle,
            itemsSeen: Self.roundsSeen,
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    tableArea
                    overlay
                }
                answerArea
            }
        }
        .correctFlash(trigger: rightAnswers)
        .haptic(.correctAnswer, trigger: rightAnswers)
        .haptic(.wrongAnswer, trigger: wrongAnswers)
        .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: panelID)
        .onChange(of: runner.history.count) { handleAnswer() }
        .sheet(isPresented: .constant(checkState != nil)) {
            if let checkState, let question {
                CountCheckSheet(
                    title: Text(question.prompt),
                    state: checkState,
                    onSubmit: { runner.answer(.count(Double($0))) },
                    onContinue: runner.continue
                )
            }
        }
    }

    private var defaultSubtitle: String {
        let round = max(table?.round ?? 0, 1)
        return String(
            localized: "Table of \(level.players + 1) · round \(round)",
            comment:
                "Casino table board subtitle: the user and the other players, then the round, e.g. 'Table of 4 · round 4'"
        )
    }

    // MARK: State

    private var question: CasinoTableDrill.Question? {
        switch runner.phase {
        case .asking(let prompt): prompt.question
        case .answered(let answered): answered.prompt.question
        default: nil
        }
    }

    private var table: TableSnapshot? {
        switch runner.phase {
        case .table(let snapshot, _): snapshot
        default: question?.table
        }
    }

    private var level: CasinoTableDrill.Level { CasinoTableDrill.ladder[runner.level - 1] }

    /// The answered question while its feedback shows: only at the levels that tell mistakes at once.
    private var answered: Runner.Answered? {
        guard case .answered(let answered) = runner.phase, answered.result.feedback != nil,
            answered.prompt.question.feedback == .immediate
        else { return nil }
        return answered
    }

    private var wrong: Runner.Answered? {
        answered.flatMap { $0.correct || $0.prompt.question.kind.isCountCheck ? nil : $0 }
    }

    /// The settled round waiting for its review (feedback after the round).
    private var roundReview: (TableSnapshot, [Runner.Answered])? {
        guard case .table(let snapshot, nil) = runner.phase, snapshot.isSettled else { return nil }
        let mistakes = runner.history.filter {
            !$0.correct && $0.result.feedback != nil && $0.prompt.question.round == snapshot.round
        }
        return (snapshot, mistakes)
    }

    private var notice: (TableSnapshot.Notice, waits: Bool)? {
        guard case .table(let snapshot, let duration) = runner.phase, let notice = snapshot.notice else { return nil }
        return (notice, duration == nil)
    }

    private var panelID: String {
        if wrong != nil { return "wrong-\(runner.history.count)" }
        if let roundReview { return "round-\(roundReview.0.round)" }
        if let notice { return "notice-\(notice.0)" }
        return "none"
    }

    private var checkState: CountCheckSheet.State? {
        guard let question, question.kind.isCountCheck else { return nil }
        switch runner.phase {
        case .asking: return .asking
        case .answered(let answered):
            guard !answered.correct, answered.prompt.question.feedback == .immediate,
                case .count(let was) = answered.result.feedback?.answer
            else { return nil }
            return .wrong(
                said: answered.answer.flatMap { if case .count(let said) = $0 { said } else { nil } }, was: was)
        default: return nil
        }
    }

    /// Moves on at once when the level keeps feedback for later, and counts right and wrong answers for the
    /// flash and haptics at the levels that tell them at once.
    private func handleAnswer() {
        guard let last = runner.history.last, case .answered = runner.phase else { return }
        if last.prompt.question.feedback == .immediate && last.result.feedback != nil {
            if last.correct { rightAnswers += 1 } else { wrongAnswers += 1 }
        } else if last.result.feedback != nil {
            runner.continue()
        }
    }

    // MARK: Table

    @ViewBuilder private var tableArea: some View {
        if let table, table.seats.contains(where: { !$0.hands.isEmpty }) {
            CasinoTableLayout(snapshot: table, showsTotals: level.hints && question?.hints != false)
        } else {
            VStack(spacing: Spacing.l) {
                if let table {
                    ShoeTrayView(tray: table.tray)
                }
                if question?.kind == .bet && question?.hints == true {
                    RampTable(ramp: ramp, onBoard: true)
                        .padding(.horizontal, Spacing.l)
                }
                Spacer(minLength: 0)
            }
            .padding(.top, Spacing.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder private var overlay: some View {
        if let wrong, let feedback = wrong.result.feedback {
            BoardScrim().transition(.opacity)
            FeedbackPanel {
                WrongAnswerHeader(
                    title: Text(feedback.answer.verdict), chosen: wrong.answer.map { Text($0.chosen) })
                Text(wrong.prompt.question.explanation(feedback))
                    .textRole(.callout)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: runner.continue) {
                    Text("Continue", comment: "Button that moves on after the feedback")
                }
                .buttonStyle(.primary)
            }
            .transition(.feedbackPanel(reduceMotion: reduceMotion))
        } else if let review = roundReview {
            BoardScrim().transition(.opacity)
            FeedbackPanel {
                RoundReviewPanel(round: review.0.round, mistakes: review.1, onContinue: runner.flip)
            }
            .transition(.feedbackPanel(reduceMotion: reduceMotion))
        } else if let notice {
            switch notice.0 {
            case .joined(let count):
                BoardScrim().transition(.opacity)
                FeedbackPanel {
                    JoinPanel(runningCount: count, waits: notice.waits, onStart: runner.flip)
                }
                .transition(.feedbackPanel(reduceMotion: reduceMotion))
            case .shuffled(let count):
                ShuffleNotice(startingCount: count)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
            }
        }
    }

    // MARK: Answers

    @ViewBuilder private var answerArea: some View {
        if let question {
            switch question.kind {
            case .bet:
                if case .asking = runner.phase {
                    ChipPicker { runner.answer(.bet($0)) }
                        .id(runner.questionCount)
                }
            case .insurance:
                InsurancePad(feedback: insuranceFeedback) { runner.answer(.insurance($0)) }
            case .play:
                AnswerPad(feedback: padFeedback, unavailable: unavailable(question)) { answer in
                    runner.answer(.play(PlayerAction(answer)))
                }
            case .runningCount, .trueCount:
                EmptyView()
            }
        }
    }

    private func unavailable(_ question: CasinoTableDrill.Question) -> Set<AnswerPad.Answer> {
        let allowed = question.turn?.allowed ?? []
        return Set(PlayerAction.allCases.filter { !allowed.contains($0) }.map(\.answer))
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

    // MARK: Summary

    static func roundsSeen(_ runner: Runner) -> Int {
        runner.history.filter { $0.prompt.question.kind == .bet }.count
    }

    static func mistakes(_ history: [Runner.Answered]) -> [SessionMistake] {
        history.compactMap { answered in
            guard !answered.correct, let feedback = answered.result.feedback else { return nil }
            let question = answered.prompt.question
            let detail: SessionMistake.Detail =
                switch feedback.answer {
                case .play(let right): .plays(you: answered.answer?.action, right: right)
                case .count(let was):
                    .count(
                        said: answered.answer.flatMap { if case .count(let said) = $0 { said } else { nil } }, was: was)
                default: .answer(you: answered.answer?.short, right: feedback.answer.short)
                }
            return SessionMistake(
                title: question.situation, detail: detail,
                replay: question.kind == .runningCount ? nil : TableReplay(question: question, feedback: feedback))
        }
    }
}

/// The mistakes of a settled round, told after the round at the middle levels.
private struct RoundReviewPanel: View {
    let round: Int
    let mistakes: [DrillRunner<CasinoTableDrill>.Answered]
    let onContinue: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            VerdictIcon(correct: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    "Round \(round): \(mistakes.count) to fix",
                    comment: "Casino table panel after a round with mistakes, e.g. 'Round 4: 2 to fix'"
                )
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
            }
        }
        .accessibilityElement(children: .combine)
        ForEach(Array(mistakes.enumerated()), id: \.offset) { _, answered in
            if let feedback = answered.result.feedback {
                VStack(alignment: .leading, spacing: 2) {
                    Text(feedback.answer.verdict)
                        .textRole(.body)
                        .foregroundStyle(Palette.textPrimary)
                    (answered.answer.map { Text($0.chosen) }
                        ?? Text("Time's up", comment: "Feedback when no answer came in time"))
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                    Text(answered.prompt.question.explanation(feedback))
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        Button(action: onContinue) {
            Text("Next round", comment: "Casino table: moves on after the round review")
        }
        .buttonStyle(.primary)
    }
}

/// Shown when the user sits down mid-shoe: the count so far, then Start.
private struct JoinPanel: View {
    let runningCount: Double
    let waits: Bool
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("You join a table mid-shoe", comment: "Casino table: panel before the first round")
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
            Text(
                "The running count so far is \(formattedCount(runningCount)). Keep counting every card from here.",
                comment: "Casino table: the count when the user sits down, e.g. 'The running count so far is +3. …'"
            )
            .textRole(.callout)
            .foregroundStyle(Palette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        if waits {
            Button(action: onStart) {
                Text("Sit down", comment: "Casino table: starts the first round")
            }
            .buttonStyle(.primary)
        }
    }
}

#Preview("Casino table, level 1") {
    if case .casinoTable(let runner, let ramp) = LiveDrill.preview(.casinoTable) {
        CasinoTableDrillView(runner: runner, ramp: ramp, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Casino table, full table, dark") {
    if case .casinoTable(let runner, let ramp) = LiveDrill.preview(.casinoTable, level: 5) {
        CasinoTableDrillView(runner: runner, ramp: ramp, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}
