import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// The exam's start screen: what the exam asks and what it takes to pass (docs/LEARNING.md, Exam).
struct ExamStartView: View {
    let chapter: Chapter
    let exam: Exam
    let onStart: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text("Chapter \(chapter.number) exam", comment: "Exam start screen title, e.g. 'Chapter 1 exam'")
                        .textRole(.summaryTitle)
                        .foregroundStyle(Palette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(chapter.localizedTitle)
                        .textRole(.secondary)
                        .foregroundStyle(Palette.textSecondary)
                }
                VStack(alignment: .leading, spacing: Spacing.m) {
                    ForEach(Array(conditions.enumerated()), id: \.offset) { _, condition in
                        ExamRow(systemImage: condition.systemImage, title: condition.text)
                    }
                }
                Text(
                    "Passing unlocks the next chapter. You can retake the exam as often as you like.",
                    comment: "Exam start screen footnote"
                )
                .textRole(.footnote)
                .foregroundStyle(Palette.textSecondary)
            }
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.background)
        .safeAreaInset(edge: .bottom) {
            Button(action: onStart) {
                Text("Start the exam", comment: "Exam start screen button")
            }
            .buttonStyle(.primary)
            .padding(Spacing.m)
        }
    }

    private struct Condition {
        var systemImage: String
        var text: String
    }

    /// The exam's conditions, from its data and the drill's ladder.
    private var conditions: [Condition] {
        var conditions: [Condition] = []
        switch exam.drill {
        case .strategyFlashcards:
            let step = StrategyFlashcardsDrill.ladder[exam.level - 1]
            conditions.append(
                Condition(
                    systemImage: "rectangle.on.rectangle",
                    text: String(
                        localized: "\(exam.questions) hands from the whole chart",
                        comment: "Exam condition, e.g. '50 hands from the whole chart'")))
            conditions.append(
                Condition(
                    systemImage: "timer",
                    text: String(
                        localized: "\(formattedSeconds(step.timeLimit)) s per decision",
                        comment: "Exam condition, e.g. '3 s per decision'")))
            if !step.showsTotal {
                conditions.append(
                    Condition(
                        systemImage: "eye.slash",
                        text: String(localized: "Hand totals hidden", comment: "Exam condition")))
            }
        case .deviations:
            let step = DeviationsDrill.ladder[exam.level - 1]
            conditions.append(
                Condition(
                    systemImage: exam.drill.systemImage,
                    text: String(
                        localized: "\(exam.questions) hands with a true count",
                        comment: "Exam condition, e.g. '40 hands with a true count'")))
            conditions.append(
                Condition(
                    systemImage: "timer",
                    text: String(
                        localized: "\(formattedSeconds(step.timeLimit)) s per decision",
                        comment: "Exam condition, e.g. '3 s per decision'")))
            if !step.showsTotal {
                conditions.append(
                    Condition(
                        systemImage: "eye.slash",
                        text: String(localized: "Hand totals hidden", comment: "Exam condition")))
            }
        case .deckCountdown:
            let step = DeckCountdownDrill.ladder[exam.level - 1]
            conditions.append(
                Condition(
                    systemImage: "timer",
                    text: String(
                        localized: "One deck in \(formattedSeconds(step.timeLimit)) s",
                        comment: "Exam condition, e.g. 'One deck in 30 s'")))
            if step.hidesCard {
                conditions.append(
                    Condition(
                        systemImage: "questionmark.square.dashed",
                        text: String(
                            localized: "One card stays hidden: name its group at the end",
                            comment: "Exam condition of the deck countdown")))
            }
            if exam.checks > 0 {
                conditions.append(
                    Condition(
                        systemImage: "number",
                        text: String(
                            localized: "\(exam.checks) running count checks along the way; the clock stops for them",
                            comment: "Exam condition, e.g. '2 running count checks along the way; …'")))
            }
        case .countToBet:
            let step = CountToBetDrill.ladder[exam.level - 1]
            let rounds = exam.questions / CountToBetDrill.Step.allCases.count
            conditions.append(
                Condition(
                    systemImage: "rectangle.stack",
                    text: String(
                        localized:
                            "\(rounds) rounds of \(step.cardsPerRound.lowerBound)–\(step.cardsPerRound.upperBound) cards, one every \(formattedSeconds(step.pace)) s",
                        comment: "Exam condition, e.g. '8 rounds of 6–10 cards, one every 0.75 s'")))
            conditions.append(
                Condition(
                    systemImage: "arrow.triangle.turn.up.right.diamond",
                    text: String(
                        localized: "After each round: running count, decks remaining, true count and bet",
                        comment: "Exam condition of the chapter 3 exam")))
            conditions.append(
                Condition(
                    systemImage: "timer",
                    text: String(
                        localized: "\(formattedSeconds(step.stepTimeLimit)) s per step; no limit on the running count",
                        comment: "Exam condition, e.g. '5 s per step; no limit on the running count'")))
        case .casinoTable:
            let step = CasinoTableDrill.ladder[exam.level - 1]
            conditions.append(
                Condition(
                    systemImage: exam.drill.systemImage,
                    text: String(
                        localized:
                            "\(exam.questions) rounds at a table of \(step.players + 1), cards every \(formattedSeconds(step.pace)) s",
                        comment: "Exam condition, e.g. '20 rounds at a table of 5, cards every 0.8 s'")))
            if let limit = step.timeLimit {
                conditions.append(
                    Condition(
                        systemImage: "timer",
                        text: String(
                            localized: "\(formattedSeconds(limit)) s per bet and decision",
                            comment: "Exam condition, e.g. '5 s per bet and decision'")))
            }
            conditions.append(
                Condition(
                    systemImage: "number",
                    text: String(
                        localized: "\(exam.checks) running or true count checks, with no time limit",
                        comment: "Exam condition, e.g. '5 running or true count checks, with no time limit'")))
        case .rulesQuiz, .hiLoValues, .runningCount, .decksRemaining, .trueCount, .betting:
            conditions.append(
                Condition(
                    systemImage: exam.drill.systemImage,
                    text: String(
                        localized: "\(exam.questions) questions · \(exam.drill.levelDescription(exam.level))",
                        comment: "Exam condition of another drill, e.g. '20 questions · 2 s per card'")))
        }
        let pass =
            if let passShare = exam.passShare {
                String(
                    localized:
                        "Pass with \(passShare.formatted(.percent.precision(.fractionLength(0)))) of bets and plays right and \(exam.passAt) of \(exam.checks) count checks",
                    comment:
                        "Exam condition of the casino table, e.g. 'Pass with 92 % of bets and plays right and 4 of 5 count checks'"
                )
            } else if exam.passAt == exam.questions {
                String(
                    localized: "Pass with all \(exam.questions) answers right",
                    comment: "Exam condition, e.g. 'Pass with all 3 answers right'")
            } else {
                String(
                    localized: "Pass with \(exam.passAt) of \(exam.questions) right",
                    comment: "Exam condition, e.g. 'Pass with 48 of 50 right'")
            }
        conditions.append(Condition(systemImage: "target", text: pass))
        conditions.append(
            Condition(
                systemImage: "lightbulb.slash",
                text: String(localized: "No hints or feedback until the end", comment: "Exam condition")))
        return conditions
    }
}

/// What an exam result screen shows, worked out once the exam is recorded.
struct ExamReport {
    var chapter: Chapter
    var result: ExamResult
    var review: ExamReview
    /// Whether the result reached the store; the screen says so if not.
    var saved: Bool
    /// The chapter this pass opened for the first time.
    var unlocked: Chapter?
}

/// The exam result: Passed or Not yet, the score, what to improve and a way back to training.
struct ExamResultView: View {
    let report: ExamReport
    let onDone: () -> Void
    let onTryAgain: () -> Void
    let onPractice: (PracticeSetup) -> Void

    @State private var appeared = false

    private var result: ExamResult { report.result }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                header
                score
                if let unlocked = report.unlocked {
                    ExamRow(
                        systemImage: "lock.open",
                        title: String(
                            localized: "Chapter \(unlocked.number) is open: \(unlocked.localizedTitle)",
                            comment: "Exam result after a pass, e.g. 'Chapter 2 is open: Running count'"))
                }
                if !report.review.areas.isEmpty {
                    improvements
                }
                actions
                if !report.saved {
                    Label {
                        Text("This exam could not be saved.", comment: "Exam result when saving failed")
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
                    Text("Done", comment: "Closes the exam result")
                }
                .buttonStyle(.glassProminent)
                .tint(Palette.textPrimary)
            }
        }
        .haptic(.examPassed, trigger: appeared) { _, new in new && result.passed }
        .haptic(.examNotYet, trigger: appeared) { _, new in new && !result.passed }
        .onAppear { appeared = true }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Label {
                if result.passed {
                    Text("Passed", comment: "Exam result title")
                } else {
                    Text("Not yet", comment: "Exam result title when the exam was not passed")
                }
            } icon: {
                Image(systemName: result.passed ? "checkmark" : "arrow.clockwise")
                    .foregroundStyle(result.passed ? Palette.success : Palette.warning)
            }
            .textRole(.summaryTitle)
            .foregroundStyle(Palette.textPrimary)
            .accessibilityAddTraits(.isHeader)
            Text(
                "Chapter \(report.chapter.number) exam · \(report.chapter.localizedTitle)",
                comment: "Exam result subtitle, e.g. 'Chapter 1 exam · Basic strategy'"
            )
            .textRole(.secondary)
            .foregroundStyle(Palette.textSecondary)
        }
    }

    private var score: some View {
        let passAt = report.chapter.exam?.passAt ?? result.questions
        return VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(result.correct, format: .number)
                .numeral(.accuracy)
                .foregroundStyle(Palette.textPrimary)
            Text(
                "of \(result.questions) right · \(passAt) needed to pass",
                comment: "Exam result under the score, e.g. 'of 50 right · 48 needed to pass'"
            )
            .textRole(.secondary)
            .foregroundStyle(Palette.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(
                "\(result.correct) of \(result.questions) right, \(passAt) needed to pass",
                comment: "VoiceOver label of the exam score"))
    }

    private var improvements: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Group {
                if result.passed {
                    Text("Still worth a look", comment: "Exam result section title after a pass with mistakes")
                } else {
                    Text("What to improve", comment: "Exam result section title")
                }
            }
            .textRole(.rowTitle)
            .foregroundStyle(Palette.textPrimary)
            .accessibilityAddTraits(.isHeader)
            ForEach(Array(report.review.areas.enumerated()), id: \.offset) { _, area in
                ExamRow(systemImage: area.systemImage, title: area.title, detail: area.detail)
            }
        }
    }

    @ViewBuilder private var actions: some View {
        VStack(spacing: Spacing.s) {
            if !result.passed, let setup = report.review.practice {
                Button {
                    onPractice(setup)
                } label: {
                    Text(
                        "Practice \(setup.drill.title)",
                        comment: "Exam result: starts a practice session, e.g. 'Practice Strategy flashcards'")
                }
                .buttonStyle(.primary)
            }
            if !result.passed {
                Button(action: onTryAgain) {
                    Text("Try again", comment: "Exam result: back to the exam start screen")
                }
                .buttonStyle(.secondary)
            }
        }
    }
}

/// An icon in a soft square with a title and an optional detail line.
private struct ExamRow: View {
    let systemImage: String
    let title: String
    var detail: String?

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
                    .textRole(.body)
                    .foregroundStyle(Palette.textPrimary)
                if let detail {
                    Text(detail)
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

extension ExamReview.Area {
    fileprivate var systemImage: String {
        switch self {
        case .strategy: "rectangle.on.rectangle"
        case .deviations: "arrow.triangle.swap"
        case .countChecks: "number"
        case .finalCount: "rectangle.stack"
        case .hiddenCard: "questionmark.square.dashed"
        case .countToBet(let step, _): step.practiceDrill.systemImage
        case .table(let kind, _): kind.systemImage
        }
    }

    fileprivate var title: String {
        switch self {
        case .strategy(let category, let missed):
            String(
                localized: "\(category.title): \(missed.count) missed",
                comment: "Exam result: mistakes in one flashcard category, e.g. 'Soft hands: 2 missed'")
        case .deviations(let group, let missed):
            String(
                localized: "\(group.title): \(missed.count) missed",
                comment: "Exam result: mistakes in one deviation group, e.g. 'Key plays: 2 missed'")
        case .countChecks(let missed):
            String(
                localized: "Running count checks: \(missed) off",
                comment: "Exam result: wrong count checks during the deck, e.g. 'Running count checks: 1 off'")
        case .finalCount:
            String(localized: "The count after the deck", comment: "Exam result: the final count was wrong")
        case .hiddenCard:
            String(localized: "The hidden card", comment: "Exam result: the hidden card's group was wrong")
        case .countToBet(let step, let missed):
            String(
                localized: "\(step.title): \(missed) missed",
                comment: "Exam result: mistakes in one step of count to bet, e.g. 'True count: 2 missed'")
        case .table(let kind, let missed):
            String(
                localized: "\(kind.title): \(missed) missed",
                comment: "Exam result: mistakes of one kind at the casino table, e.g. 'Plays: 2 missed'")
        }
    }

    fileprivate var detail: String {
        switch self {
        case .strategy(_, let missed):
            missed.map { situation in
                String(
                    localized: "\(situation.row.title) against \(situation.dealer.symbol)",
                    comment: "A flashcard mistake in the summary, e.g. 'Soft 17 against 3'")
            }
            .formatted(.list(type: .and))
        case .deviations(_, let missed):
            missed.map(\.name).formatted(.list(type: .and))
        case .countChecks:
            String(
                localized: "Keep the count steady while the cards go by.",
                comment: "Exam result: advice on count checks")
        case .finalCount:
            String(
                localized: "Keep counting to the very last card.", comment: "Exam result: advice on the final count")
        case .hiddenCard:
            String(
                localized: "A full deck counts to 0: the final count tells you the hidden card's group.",
                comment: "Exam result: advice on the hidden card (balanced system)")
        case .countToBet(let step, _):
            switch step {
            case .runningCount:
                String(
                    localized: "Start from the count you are given and add every card of the round.",
                    comment: "Exam result: advice on the running count step")
            case .decksRemaining:
                String(
                    localized: "Judge the discard tray in half decks and take it from the shoe's decks.",
                    comment: "Exam result: advice on the decks remaining step")
            case .trueCount:
                String(
                    localized: "Divide by the decks remaining and always round down, also below zero.",
                    comment: "Exam result: advice on the true count step")
            case .bet:
                String(
                    localized: "Bet what your ramp says at your true count.",
                    comment: "Exam result: advice on the bet step")
            }
        case .table(let kind, _):
            switch kind {
            case .bet:
                String(
                    localized: "Before each round, turn the count into a true count and bet what your ramp says.",
                    comment: "Exam result: advice on bets at the casino table")
            case .insurance:
                String(
                    localized: "Take insurance only at or above its index.",
                    comment: "Exam result: advice on insurance at the casino table")
            case .play:
                String(
                    localized: "Play basic strategy and switch to a deviation once the true count reaches its index.",
                    comment: "Exam result: advice on plays at the casino table")
            case .runningCount:
                String(
                    localized: "Count every card at the table, the other players' and the dealer's too.",
                    comment: "Exam result: advice on running count checks at the casino table")
            case .trueCount:
                String(
                    localized: "Divide by the decks remaining and always round down, also below zero.",
                    comment: "Exam result: advice on the true count step")
            }
        }
    }
}

// MARK: - Previews

extension ExamReport {
    /// A chapter 1 exam with four mistakes, for previews.
    static func preview(passed: Bool) -> ExamReport {
        let curriculum = try! Curriculum.builtIn()
        let situations = StrategySituation.all(in: try! StrategyChart.builtIn(for: .standard))
        let mistakes = passed ? ["soft-18-vs-9"] : ["soft-18-vs-9", "pair-8-vs-A", "pair-9-vs-7", "hard-16-vs-T"]
        let result = ExamResult(
            chapter: "basic-strategy", passed: passed, correct: 50 - mistakes.count, questions: 50, date: .now,
            mistakes: mistakes)
        return ExamReport(
            chapter: curriculum.chapters[0],
            result: result,
            review: ExamReview(result: result, situations: situations),
            saved: true,
            unlocked: passed ? curriculum.chapters[1] : nil
        )
    }
}

#Preview("Start, chapter 1") {
    let chapter = try! Curriculum.builtIn().chapters[0]
    NavigationStack {
        ExamStartView(chapter: chapter, exam: chapter.exam!, onStart: {})
    }
}

#Preview("Start, chapter 2, dark") {
    let chapter = try! Curriculum.builtIn().chapters[1]
    NavigationStack {
        ExamStartView(chapter: chapter, exam: chapter.exam!, onStart: {})
    }
    .preferredColorScheme(.dark)
}

#Preview("Result, passed") {
    NavigationStack {
        ExamResultView(report: .preview(passed: true), onDone: {}, onTryAgain: {}, onPractice: { _ in })
    }
}

#Preview("Result, not yet") {
    NavigationStack {
        ExamResultView(report: .preview(passed: false), onDone: {}, onTryAgain: {}, onPractice: { _ in })
    }
}

#Preview("Result, deck countdown not yet, dark") {
    let curriculum = try! Curriculum.builtIn()
    let result = ExamResult(
        chapter: "running-count", passed: false, correct: 1, questions: 3, date: .now,
        mistakes: [DeckCountdownDrill.checkItem, DeckCountdownDrill.hiddenCardItem])
    NavigationStack {
        ExamResultView(
            report: ExamReport(
                chapter: curriculum.chapters[1], result: result, review: ExamReview(result: result, situations: []),
                saved: true),
            onDone: {}, onTryAgain: {}, onPractice: { _ in })
    }
    .preferredColorScheme(.dark)
}
