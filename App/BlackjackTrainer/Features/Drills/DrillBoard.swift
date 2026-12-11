import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// What a finished drill hands to whoever presented it: the engine's summary plus what only the screen knows.
struct DrillOutcome {
    var summary: SessionSummary
    /// Hands, cards or questions seen, for the summary's middle stat.
    var itemsSeen: Int
    var mistakes: [SessionMistake]
}

/// One wrong answer, ready for the summary's "Mistakes to review".
struct SessionMistake: Identifiable, Hashable {
    enum Detail: Hashable {
        /// A strategy answer: the user's play (`nil` when the time ran out) and the right one.
        case plays(you: PlayerAction?, right: PlayerAction)
        /// A count: what the user said (`nil` when the time ran out) and the count.
        case count(said: Double?, was: Double)
        /// Any other answer, in words.
        case answer(you: String?, right: String)
    }

    let id = UUID()
    var title: String
    var detail: Detail
    /// A casino table mistake that can be played again in the same situation (D22 C2).
    var replay: TableReplay? = nil
}

/// The drill board every drill shares: top bar with close and pause, the answer timer, the drill's own content,
/// and the paused cover. It runs the session (`.task`) and reports the outcome once the session has finished.
struct DrillBoard<D: Drill, Content: View>: View {
    let runner: DrillRunner<D>
    let kind: DrillKind
    /// The line under the title; by default the level in words and the question number.
    var subtitle: String?
    let itemsSeen: (DrillRunner<D>) -> Int
    let mistakes: ([DrillRunner<D>.Answered]) -> [SessionMistake]
    let onFinish: (DrillOutcome) -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            BoardTopBar(
                title: Text(kind.title),
                subtitle: Text(subtitle ?? defaultSubtitle),
                isPaused: runner.isPaused,
                onClose: runner.close,
                onPauseToggle: runner.togglePause
            )
            timer
                .padding(.horizontal, Spacing.m)
                .padding(.top, Spacing.s)
            ZStack {
                content()
                    .accessibilityHidden(runner.isPaused)
                if runner.isPaused {
                    PausedCover(onResume: runner.togglePause)
                        .transition(.opacity)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .boardBackground()
        .animation(Motion.standard, value: runner.isPaused)
        .haptic(.timerExpired, trigger: runner.timeoutCount)
        .task { await runner.run() }
        .onChange(of: runner.summary) { _, summary in
            guard let summary else { return }
            onFinish(DrillOutcome(summary: summary, itemsSeen: itemsSeen(runner), mistakes: mistakes(runner.history)))
        }
    }

    private var defaultSubtitle: String {
        let level = kind.levelDescription(runner.level)
        guard let limit = runner.questionLimit, limit > 1 else { return level }
        let number = min(max(runner.questionCount, 1), limit)
        return String(
            localized: "\(level) · \(number) of \(limit)",
            comment: "Drill board subtitle: the level in words, then the question number, e.g. '5 s per hand · 3 of 20'"
        )
    }

    @ViewBuilder private var timer: some View {
        if let countdown = runner.countdown {
            TimelineView(.animation(paused: countdown.runningSince == nil)) { context in
                AnswerTimerBar(remaining: countdown.fraction(at: context.date))
            }
        } else {
            Color.clear.frame(height: 4)
        }
    }
}

/// Covers the board while the drill is paused, so the cards cannot be studied with the clock stopped.
private struct PausedCover: View {
    let onResume: () -> Void

    var body: some View {
        VStack(spacing: Spacing.l) {
            Image(systemName: "pause.circle")
                .font(.largeTitle)
                .foregroundStyle(Palette.textSecondary)
                .accessibilityHidden(true)
            Text("Paused", comment: "Drill board while paused")
                .textRole(.sheetTitle)
                .foregroundStyle(Palette.textPrimary)
            Button(action: onResume) {
                Text("Resume", comment: "Button that continues a paused drill")
            }
            .buttonStyle(.primary)
            .frame(maxWidth: 280)
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.regularMaterial)
    }
}

/// The circle with an icon that heads a right or wrong answer's feedback.
struct VerdictIcon: View {
    let correct: Bool

    var body: some View {
        Image(systemName: correct ? "checkmark" : "xmark")
            .font(.headline)
            .foregroundStyle(correct ? Palette.success : Palette.error)
            .frame(width: 36, height: 36)
            .background(correct ? Palette.accentSoft : Palette.errorSoft, in: .circle)
            .accessibilityHidden(true)
    }
}

/// The feedback panel's frame: sheet material, rounded, risen above the answer area (docs/DESIGN.md).
struct FeedbackPanel<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ViewThatFits(in: .vertical) {
            panel
            ScrollView { panel }
                .scrollBounceBehavior(.basedOnSize)
        }
        .background(.regularMaterial, in: .rect(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, Spacing.xs)
        .padding(.bottom, Spacing.xs)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            content()
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The scrim behind a feedback panel: black at 28 %.
struct BoardScrim: View {
    var body: some View {
        Color.black.opacity(0.28)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}
