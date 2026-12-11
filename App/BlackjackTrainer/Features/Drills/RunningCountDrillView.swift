import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Chapter 2's running count: cards (alone or in groups) in the centre at the level's pace, and at a random moment
/// the count check sheet. A right count shows a toast and dealing goes on; a wrong one shows the count and Review.
/// The running count is never on screen or read by VoiceOver during the drill. At the table view levels (D22 D1) the
/// dealer and players play rounds on the table instead.
struct RunningCountDrillView: View {
    typealias Runner = DrillRunner<RunningCountDrill>

    let runner: Runner
    let system: CountingSystem
    let decks: Int
    var subtitle: String?
    let onFinish: (DrillOutcome) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var toast: ToastMessage?
    /// The last table of the table view, kept under the count check.
    @State private var lastTable: TableSnapshot?

    var body: some View {
        DrillBoard(
            runner: runner,
            kind: .runningCount,
            subtitle: subtitle,
            itemsSeen: { $0.cardsShown },
            mistakes: Self.mistakes,
            onFinish: onFinish
        ) {
            VStack(spacing: Spacing.xl) {
                if let table {
                    CasinoTableLayout(snapshot: table, showsTray: false)
                } else {
                    Spacer()
                    cards
                    Spacer()
                }
                if runner.questionCount == 0 {
                    Text(
                        "The count is never shown. A check comes at a random moment.",
                        comment: "Hint at the bottom of the running count drill until the first check"
                    )
                    .textRole(.footnote)
                    .foregroundStyle(Palette.onBoardSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.l)
                }
            }
            .padding(.bottom, Spacing.m)
            .frame(maxWidth: .infinity)
        }
        .toast($toast)
        .onChange(of: runner.phase) { _, phase in
            switch phase {
            case .table(let snapshot, _): lastTable = snapshot
            case .showing, .shuffled: lastTable = nil
            default: break
            }
        }
        .haptic(.countCheck, trigger: runner.questionCount)
        .onChange(of: runner.correctCount) {
            guard case .answered(let answered) = runner.phase, let feedback = answered.result.feedback else { return }
            toast = ToastMessage(
                String(
                    localized: "Correct, \(formattedCount(feedback.runningCount))",
                    comment: "Toast after a right count, e.g. 'Correct, +2'"))
        }
        .sheet(isPresented: .constant(sheetState != nil)) {
            if let sheetState {
                CountCheckSheet(
                    title: Text("What's the running count?", comment: "Count check sheet title"),
                    state: sheetState,
                    review: feedback?.review ?? [],
                    startingCount: feedback?.startingCount ?? 0,
                    system: system,
                    onSubmit: { runner.answer(Double($0)) },
                    onContinue: runner.continue
                )
            }
        }
    }

    /// The table to show: the one being dealt, or the last one while a check waits.
    private var table: TableSnapshot? {
        if case .table(let snapshot, _) = runner.phase { return snapshot }
        if case .showing = runner.phase { return nil }
        return lastTable
    }

    private var feedback: RunningCountDrill.Feedback? {
        if case .answered(let answered) = runner.phase { answered.result.feedback } else { nil }
    }

    /// The sheet shows while a check waits and after a wrong count; a right one closes it at once.
    private var sheetState: CountCheckSheet.State? {
        switch runner.phase {
        case .asking: return .asking
        case .answered(let answered):
            guard !answered.correct, let feedback = answered.result.feedback else { return nil }
            return .wrong(said: answered.answer, was: feedback.runningCount)
        default: return nil
        }
    }

    @ViewBuilder private var cards: some View {
        let shown: [Card] = if case .showing(let cards, _) = runner.phase { cards } else { [] }
        let width = shown.count > 1 ? PlayingCardView.Width.player : PlayingCardView.Width.countDrill
        ZStack {
            if case .shuffled = runner.phase {
                ShuffleNotice(startingCount: system.initialRunningCount(decks: decks))
                    .transition(.opacity)
            } else if !shown.isEmpty {
                HStack(spacing: shown.count > 3 ? -24 : 10) {
                    ForEach(Array(shown.enumerated()), id: \.offset) { _, card in
                        PlayingCardView(card, width: width)
                    }
                }
                .id(runner.showCount)
                .transition(.countCard(width: width, reduceMotion: reduceMotion))
            }
        }
        .frame(height: PlayingCardView.Width.countDrill * 1.4)
        .frame(maxWidth: .infinity)
        .animation(Motion.animation(Motion.countCard, reduceMotion: reduceMotion), value: runner.showCount)
        .animation(Motion.standard, value: runner.phase == .shuffled)
    }

    static func mistakes(_ history: [Runner.Answered]) -> [SessionMistake] {
        history.compactMap { answered in
            guard !answered.correct, let feedback = answered.result.feedback else { return nil }
            return SessionMistake(
                title: String(
                    localized:
                        "Check \(answered.prompt.question.number), after \(answered.prompt.question.cardsSinceCheck) cards",
                    comment: "A running count mistake in the summary, e.g. 'Check 3, after 12 cards'"),
                detail: .count(said: answered.answer, was: feedback.runningCount)
            )
        }
    }
}

/// Shown for a moment when the cut card comes out.
struct ShuffleNotice: View {
    let startingCount: Double

    var body: some View {
        VStack(spacing: Spacing.s) {
            Image(systemName: "shuffle")
                .font(.largeTitle)
                .accessibilityHidden(true)
            Text("Shuffle", comment: "Running count drill: the shoe is shuffled")
                .textRole(.sheetTitle)
            Text(
                "The count starts again at \(formattedCount(startingCount)).",
                comment: "Running count drill after a shuffle, e.g. 'The count starts again at 0.'"
            )
            .textRole(.secondary)
            .multilineTextAlignment(.center)
        }
        .foregroundStyle(Palette.onBoard)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Running count") {
    if case .runningCount(let runner, let system, let decks) = LiveDrill.preview(.runningCount) {
        RunningCountDrillView(runner: runner, system: system, decks: decks, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Running count, groups, dark") {
    if case .runningCount(let runner, let system, let decks) = LiveDrill.preview(.runningCount, level: 7) {
        RunningCountDrillView(runner: runner, system: system, decks: decks, onFinish: { _ in })
            .previewEnvironment()
            .preferredColorScheme(.dark)
    }
}

#Preview("Running count, table view") {
    if case .runningCount(let runner, let system, let decks) = LiveDrill.preview(.runningCount, level: 9) {
        RunningCountDrillView(runner: runner, system: system, decks: decks, onFinish: { _ in })
            .previewEnvironment()
    }
}

#Preview("Shuffle notice") {
    ShuffleNotice(startingCount: 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .boardBackground()
}
