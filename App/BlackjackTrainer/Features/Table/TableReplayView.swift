import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// A casino table mistake kept for the summary: the question as it was asked (the table at that moment) and the
/// engine's right answer.
struct TableReplay: Hashable, Identifiable {
    var question: CasinoTableDrill.Question
    var feedback: CasinoTableDrill.Feedback

    var id: Self { self }
}

/// Replays a mistake (D22 C2): the same table, the same question, answered again and graded against the stored
/// right answer. The running count of the moment is given, since the cards before it cannot be shown again; the
/// true count is still the user's to work out from it and the tray.
struct TableReplayView: View {
    let replay: TableReplay
    var ramp: BetRamp = .standard

    @Environment(\.dismiss) private var dismiss
    @State private var given: CasinoTableDrill.Answer?
    @State private var attempt = 0

    private var question: CasinoTableDrill.Question { replay.question }
    private var feedback: CasinoTableDrill.Feedback { replay.feedback }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    board
                    if let given {
                        BoardScrim().transition(.opacity)
                        FeedbackPanel { result(given) }
                            .transition(.opacity)
                    }
                }
                if given == nil {
                    answerArea
                        .id(attempt)
                }
            }
            .boardBackground()
            .navigationTitle(Text("Replay", comment: "Title of the casino table mistake replay"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { dismiss() }
                }
            }
            .animation(Motion.standard, value: given)
        }
    }

    // MARK: Board

    @ViewBuilder private var board: some View {
        VStack(spacing: Spacing.s) {
            VStack(spacing: Spacing.xxs) {
                Text(question.situation)
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.onBoard)
                if question.kind != .runningCount {
                    Text(
                        "Running count at this moment: \(formattedCount(feedback.runningCount))",
                        comment: "Casino table replay: the count the user should have had"
                    )
                    .textRole(.footnote)
                    .foregroundStyle(Palette.onBoardSecondary)
                }
                Text(question.prompt)
                    .textRole(.footnote)
                    .foregroundStyle(Palette.onBoardSecondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .padding(.top, Spacing.s)
            if question.table.seats.contains(where: { !$0.hands.isEmpty }) {
                CasinoTableLayout(snapshot: question.table, showsTotals: question.hints)
            } else {
                ShoeTrayView(tray: question.table.tray)
                if question.kind == .bet && question.hints {
                    RampTable(ramp: ramp, onBoard: true)
                        .padding(.horizontal, Spacing.l)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Answers

    @ViewBuilder private var answerArea: some View {
        switch question.kind {
        case .bet:
            ChipPicker { answer(.bet($0)) }
        case .insurance:
            InsurancePad { answer(.insurance($0)) }
        case .play:
            AnswerPad(unavailable: unavailable) { answer(.play(PlayerAction($0))) }
        case .runningCount, .trueCount:
            KeypadPanel { answer(.count(Double($0))) }
        }
    }

    private var unavailable: Set<AnswerPad.Answer> {
        let allowed = question.turn?.allowed ?? []
        return Set(PlayerAction.allCases.filter { !allowed.contains($0) }.map(\.answer))
    }

    private func answer(_ answer: CasinoTableDrill.Answer) {
        given = answer
    }

    // MARK: Result

    @ViewBuilder
    private func result(_ given: CasinoTableDrill.Answer) -> some View {
        let right = feedback.isRight(given)
        if right {
            HStack(alignment: .top, spacing: Spacing.s) {
                VerdictIcon(correct: true)
                Text(feedback.answer.verdict)
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.textPrimary)
            }
            .accessibilityElement(children: .combine)
        } else {
            WrongAnswerHeader(title: Text(feedback.answer.verdict), chosen: Text(given.chosen))
        }
        Text(question.explanation(feedback))
            .textRole(.callout)
            .foregroundStyle(Palette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
        if right {
            Button {
                dismiss()
            } label: {
                Text("Done", comment: "Closes the casino table replay")
            }
            .buttonStyle(.primary)
        } else {
            Button {
                self.given = nil
                attempt += 1
            } label: {
                Text("Try again", comment: "Casino table replay: answer the same situation again")
            }
            .buttonStyle(.primary)
        }
    }
}

extension TableReplay {
    /// A play at a table dealt by the engine, for previews.
    static var preview: TableReplay {
        let advisor = try! StrategyAdvisor(rules: .standard, countingSystem: "hi-lo")
        var drill = CasinoTableDrill(advisor: advisor, level: 2, seed: 5)
        while let step = drill.nextStep() {
            guard case .ask(let prompt) = step else { continue }
            let feedback = drill.evaluate(nil, to: prompt.question).feedback
            if prompt.question.kind == .play {
                return TableReplay(question: prompt.question, feedback: feedback)
            }
            drill.answered(prompt.question, answer: feedback.answer, correct: true, at: .now)
        }
        preconditionFailure("A session has plays")
    }
}

#Preview("Replay a play") {
    TableReplayView(replay: .preview)
}
