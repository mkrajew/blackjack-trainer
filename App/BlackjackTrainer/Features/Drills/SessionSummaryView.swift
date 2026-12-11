import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Everything the session summary shows, worked out once the session is recorded.
struct SessionReport {
    enum Difficulty: Equatable {
        case up(to: Int)
        case down(to: Int)
        case same(Int)
        /// A fixed level session: the stored level does not move.
        case fixed(Int)
    }

    struct MilestoneProgress {
        var title: String
        var share: Double
    }

    var setup: PracticeSetup
    var outcome: DrillOutcome
    /// Whether the session reached the store; the summary says so if not.
    var saved: Bool
    var difficulty: Difficulty
    /// The milestone the drill works towards now, `nil` when the chapter's milestones for it are all reached.
    var milestone: MilestoneProgress?
    /// The title of a milestone this session completed.
    var completedMilestone: String?

    var kind: DrillKind { setup.drill }
    var summary: SessionSummary { outcome.summary }

    init(
        setup: PracticeSetup,
        outcome: DrillOutcome,
        saved: Bool,
        progress: LearnerProgress,
        progressBefore: LearnerProgress? = nil,
        situations: [StrategySituation],
        deviations: [DeviationSituation] = Curriculum.standardDeviations,
        curriculum: Curriculum? = try? Curriculum.builtIn()
    ) {
        self.setup = setup
        self.outcome = outcome
        self.saved = saved
        let summary = outcome.summary
        if summary.adaptiveState == nil {
            difficulty = .fixed(summary.endLevel)
        } else if summary.endLevel > summary.startLevel {
            difficulty = .up(to: summary.endLevel)
        } else if summary.endLevel < summary.startLevel {
            difficulty = .down(to: summary.endLevel)
        } else {
            difficulty = .same(summary.endLevel)
        }
        if let curriculum,
            let next = curriculum.nextMilestone(
                for: setup.drill, progress: progress, situations: situations, deviations: deviations)
        {
            milestone = MilestoneProgress(
                title: next.localizedTitle,
                share: curriculum.share(
                    of: next, progress: progress, situations: situations, deviations: deviations))
        } else {
            milestone = nil
        }
        if let curriculum, let progressBefore,
            let before = curriculum.nextMilestone(
                for: setup.drill, progress: progressBefore, situations: situations, deviations: deviations),
            curriculum.isReached(before, progress: progress, situations: situations, deviations: deviations)
        {
            completedMilestone = before.localizedTitle
        }
    }
}

/// After every session: accuracy, average answer time, items seen, best streak, the difficulty change in words,
/// milestone progress and the mistakes to review (docs/DESIGN.md, Session summary).
struct SessionSummaryView: View {
    let report: SessionReport
    let onDone: () -> Void
    let onPracticeAgain: () -> Void

    @Environment(AppSettings.self) private var settings
    @State private var replaying: TableReplay?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                header
                accuracy
                stats
                if report.kind == .casinoTable {
                    TableBreakdown(records: report.summary.records)
                }
                VStack(spacing: Spacing.m) {
                    difficultyRow
                    if let completed = report.completedMilestone {
                        SummaryRow(
                            systemImage: "checkmark",
                            title: String(
                                localized: "Milestone reached: \(completed)",
                                comment:
                                    "Session summary: this session completed a milestone, e.g. 'Milestone reached: Hard hands'"
                            ),
                            detail: String(localized: "Well done.", comment: "Session summary after a milestone")
                        )
                    }
                    milestoneRow
                }
                mistakes
                if !report.saved {
                    Label {
                        Text("This session could not be saved.", comment: "Session summary when saving failed")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                    .textRole(.footnote)
                    .foregroundStyle(Palette.warning)
                }
            }
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.background)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(action: onDone) {
                    Text("Done", comment: "Closes the session summary")
                }
                .buttonStyle(.glassProminent)
                .tint(Palette.textPrimary)
            }
        }
        .summaryHaptics(levelChanged: changedLevel, milestoneCompleted: report.completedMilestone != nil)
        .sheet(item: $replaying) { replay in
            TableReplayView(replay: replay, ramp: settings.betRamp)
        }
    }

    private var changedLevel: Bool {
        switch report.difficulty {
        case .up, .down: true
        case .same, .fixed: false
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("Session complete", comment: "Session summary title")
                .textRole(.summaryTitle)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(settingsLine)
                .textRole(.secondary)
                .foregroundStyle(Palette.textSecondary)
        }
    }

    private var settingsLine: String {
        let level = report.kind.levelDescription(report.summary.startLevel)
        return String(
            localized: "\(report.kind.title) · \(level)",
            comment: "Session summary: the drill and its settings, e.g. 'Running count · A card every 1 s'")
    }

    private var accuracy: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(report.summary.accuracy ?? 0, format: .percent.precision(.fractionLength(0)))
                .numeral(.accuracy)
                .foregroundStyle(Palette.textPrimary)
            Text("Accuracy", comment: "Session summary: label under the accuracy numeral")
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
            Text(report.kind.answeredCount(report.summary.correctCount, of: report.summary.records.count))
                .textRole(.secondary)
                .foregroundStyle(Palette.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var stats: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            stat(
                value: report.summary.averageResponseTime.map {
                    String(
                        localized: "\(formattedSeconds(.seconds(roundedSeconds($0)))) s",
                        comment: "A time in seconds, e.g. '2.4 s'")
                } ?? "–",
                label: String(localized: "Average answer", comment: "Session summary stat: average answer time"))
            stat(value: report.outcome.itemsSeen.formatted(), label: itemsLabel)
            stat(
                value: report.summary.bestStreak.formatted(),
                label: String(localized: "Best streak", comment: "Session summary stat: most right answers in a row"))
        }
    }

    private func roundedSeconds(_ duration: Duration) -> Double {
        let parts = duration.components
        let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        return (seconds * 10).rounded() / 10
    }

    private var itemsLabel: String {
        switch report.kind {
        case .strategyFlashcards, .deviations:
            String(localized: "Hands", comment: "Session summary stat: hands seen")
        case .hiLoValues, .runningCount, .deckCountdown:
            String(localized: "Cards seen", comment: "Session summary stat: cards seen")
        case .rulesQuiz, .decksRemaining, .trueCount:
            String(localized: "Questions", comment: "Session summary stat: questions answered")
        case .betting: String(localized: "Bets", comment: "Session summary stat: bets placed")
        case .countToBet: String(localized: "Cards seen", comment: "Session summary stat: cards seen")
        case .casinoTable: String(localized: "Rounds", comment: "Session summary stat: rounds played at the table")
        }
    }

    private func stat(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(value)
                .textRole(.statValue)
                .monospacedDigit()
                .foregroundStyle(Palette.textPrimary)
            Text(label)
                .textRole(.footnote)
                .foregroundStyle(Palette.textSecondary)
        }
        .padding(.top, Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.textPrimary).frame(height: 2)
        }
        .accessibilityElement(children: .combine)
    }

    private var difficultyRow: some View {
        let kind = report.kind
        let window = AdaptiveConfig.standard(for: kind).window
        let (icon, title, detail): (String, String, String) =
            switch report.difficulty {
            case .up(let level):
                (
                    "arrow.up",
                    String(
                        localized: "Level up: \(kind.levelDescription(level))",
                        comment: "Session summary: the level went up, e.g. 'Level up: A card every 1 s'"),
                    String(localized: "Based on your last \(window) answers", comment: "Session summary")
                )
            case .down(let level):
                (
                    "arrow.down",
                    String(
                        localized: "Level down: \(kind.levelDescription(level))",
                        comment: "Session summary: the level went down, e.g. 'Level down: 7 s per hand'"),
                    String(localized: "Based on your last \(window) answers", comment: "Session summary")
                )
            case .same(let level):
                (
                    "equal",
                    String(
                        localized: "Same level: \(kind.levelDescription(level))",
                        comment: "Session summary: the level did not change"),
                    String(localized: "Based on your last \(window) answers", comment: "Session summary")
                )
            case .fixed(let level):
                (
                    "lock",
                    String(
                        localized: "Fixed level: \(kind.levelDescription(level))",
                        comment: "Session summary: practice at a level the user chose"),
                    String(
                        localized: "Practice at a fixed level does not change your level.",
                        comment: "Session summary for a fixed level session")
                )
            }
        return SummaryRow(systemImage: icon, title: title, detail: detail)
    }

    @ViewBuilder private var milestoneRow: some View {
        if let milestone = report.milestone {
            SummaryRow(
                systemImage: "flag",
                title: milestone.title,
                detail: String(
                    localized: "\(milestone.share.formatted(.percent.precision(.fractionLength(0)))) of the way",
                    comment: "Session summary: progress towards a milestone, e.g. '60 % of the way'"),
                progress: milestone.share
            )
        } else {
            SummaryRow(
                systemImage: "checkmark",
                title: String(
                    localized: "Milestones reached", comment: "Session summary: no milestone left for this drill"),
                detail: String(
                    localized: "Every milestone of this drill is done.", comment: "Session summary")
            )
        }
    }

    private var mistakes: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Mistakes to review", comment: "Session summary section title")
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if report.outcome.mistakes.isEmpty {
                Text("Clean session. Nothing to review.", comment: "Session summary without mistakes")
                    .textRole(.secondary)
                    .foregroundStyle(Palette.textSecondary)
            } else {
                ForEach(report.outcome.mistakes) { mistake in
                    MistakeRow(mistake: mistake, onReplay: { replaying = mistake.replay })
                    Divider()
                }
            }
            Button(action: onPracticeAgain) {
                if (report.kind == .strategyFlashcards || report.kind == .deviations)
                    && !report.outcome.mistakes.isEmpty
                {
                    Text("Practice these mistakes", comment: "Starts another session; missed hands come back first")
                } else {
                    Text("Practice again", comment: "Starts another session of the same drill")
                }
            }
            .buttonStyle(.secondary)
            .padding(.top, Spacing.xs)
        }
    }
}

private struct SummaryRow: View {
    let systemImage: String
    let title: String
    let detail: String
    var progress: Double?

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            Image(systemName: systemImage)
                .font(.headline)
                .foregroundStyle(Palette.accent)
                .frame(width: 34, height: 34)
                .background(Palette.accentSoft, in: .rect(cornerRadius: Radius.s, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.textPrimary)
                Text(detail)
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textSecondary)
                if let progress {
                    Capsule()
                        .fill(Palette.fill)
                        .frame(height: 6)
                        .overlay(alignment: .leading) {
                            GeometryReader { proxy in
                                Capsule()
                                    .fill(Palette.accent)
                                    .frame(width: proxy.size.width * min(max(progress, 0), 1))
                            }
                        }
                        .padding(.top, Spacing.xxs)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct MistakeRow: View {
    let mistake: SessionMistake
    var onReplay: () -> Void = {}

    var body: some View {
        HStack(alignment: .center, spacing: Spacing.s) {
            details
                .frame(maxWidth: .infinity, alignment: .leading)
            if mistake.replay != nil {
                Button(action: onReplay) {
                    Label {
                        Text("Replay", comment: "Session summary: plays a casino table mistake again")
                    } icon: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                }
                .buttonStyle(.bordered)
                .tint(Palette.accent)
                .frame(minHeight: HitTarget.minimum)
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(mistake.title)
                .textRole(.body)
                .foregroundStyle(Palette.textPrimary)
            switch mistake.detail {
            case .plays(let you, let right):
                HStack(spacing: Spacing.xs) {
                    Text("You", comment: "Session summary: label before the user's play")
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                    if let you {
                        ActionTag(you.tag, label: Text(you.title))
                    } else {
                        Text("No answer", comment: "Session summary: the time ran out")
                            .textRole(.footnote)
                            .foregroundStyle(Palette.textSecondary)
                    }
                    Text("Right", comment: "Session summary: label before the right play")
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                        .padding(.leading, Spacing.xs)
                    ActionTag(right.tag, label: Text(right.title))
                }
            case .count(let said, let was):
                Group {
                    if let said {
                        Text(
                            "You said \(formattedCount(said)), the count was \(formattedCount(was))",
                            comment: "Session summary: a wrong count, e.g. 'You said +4, the count was +5'")
                    } else {
                        Text(
                            "No answer in time, the count was \(formattedCount(was))",
                            comment: "Session summary: a count that timed out")
                    }
                }
                .textRole(.secondary)
                .foregroundStyle(Palette.textSecondary)
            case .answer(let you, let right):
                Group {
                    if let you {
                        Text("You said \(you), right: \(right)", comment: "Session summary: a wrong answer in words")
                    } else {
                        Text("No answer in time, right: \(right)", comment: "Session summary: a timed out answer")
                    }
                }
                .textRole(.secondary)
                .foregroundStyle(Palette.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Plays the level change and milestone haptics when the summary appears (docs/DESIGN.md, Haptics).
    fileprivate func summaryHaptics(levelChanged: Bool, milestoneCompleted: Bool) -> some View {
        modifier(SummaryHaptics(levelChanged: levelChanged, milestoneCompleted: milestoneCompleted))
    }
}

private struct SummaryHaptics: ViewModifier {
    let levelChanged: Bool
    let milestoneCompleted: Bool
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .haptic(.difficultyChanged, trigger: appeared) { _, new in new && levelChanged && !milestoneCompleted }
            .haptic(.milestoneCompleted, trigger: appeared) { _, new in new && milestoneCompleted }
            .onAppear { appeared = true }
    }
}

extension SessionReport {
    /// A finished flashcards session with two mistakes, for previews.
    static var preview: SessionReport {
        let date = Date.now
        func record(_ item: String, _ correct: Bool, _ seconds: Double) -> AnswerRecord {
            AnswerRecord(
                drill: .strategyFlashcards, item: item, correct: correct, responseTime: .seconds(seconds), level: 2,
                date: date)
        }
        let records = (0..<20).map { index in
            record(
                "hard-\(5 + index % 15)-vs-\(index % 9 + 2)", index != 6 && index != 13, 2.1 + Double(index % 5) * 0.4)
        }
        let summary = SessionSummary(
            drill: .strategyFlashcards, records: records, startLevel: 2, endLevel: 3,
            adaptiveState: AdaptiveController.State(level: 3))
        let outcome = DrillOutcome(
            summary: summary,
            itemsSeen: 20,
            mistakes: [
                SessionMistake(title: "Soft 17 against 3", detail: .plays(you: .hit, right: .double)),
                SessionMistake(title: "Hard 16 against 10", detail: .plays(you: .hit, right: .surrender)),
            ]
        )
        return SessionReport(
            setup: PracticeSetup(drill: .strategyFlashcards), outcome: outcome, saved: true,
            progress: LearnerProgress(), situations: [])
    }
}

#Preview("Summary") {
    NavigationStack {
        SessionSummaryView(report: .preview, onDone: {}, onPracticeAgain: {})
    }
}

#Preview("Summary, counting, dark") {
    var report = SessionReport.preview
    report.setup = PracticeSetup(drill: .runningCount, level: .fixed(4))
    report.difficulty = .fixed(4)
    report.outcome.itemsSeen = 143
    report.outcome.mistakes = [
        SessionMistake(title: "Check 3, after 12 cards", detail: .count(said: 4, was: 5))
    ]
    return NavigationStack {
        SessionSummaryView(report: report, onDone: {}, onPracticeAgain: {})
    }
    .preferredColorScheme(.dark)
}
