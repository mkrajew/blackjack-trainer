import DesignSystem
import SwiftUI
import TrainingKit

/// One chapter on the map: its numeral, title and status, and when expanded its milestone segments, milestones,
/// lessons and exam (docs/DESIGN.md, Learn).
struct ChapterRow: View {
    let chapter: Chapter
    let path: LearningPath
    let isCurrent: Bool
    let isExpanded: Bool
    let onToggle: () -> Void
    let open: (LearnDestination) -> Void

    private var status: Curriculum.Status { path.status(of: chapter) }
    private var canExpand: Bool { status != .comingLater && status != .locked }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(Palette.separator)
                .frame(height: 1)
                .accessibilityHidden(true)
            HStack(alignment: .top, spacing: Spacing.m) {
                Text(chapter.number, format: .number)
                    .numeral(.chapter(isCurrent: isCurrent))
                    .foregroundStyle(numeralColor)
                    .frame(minWidth: 40, alignment: .leading)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.s) {
                    header
                    if isExpanded && canExpand {
                        ChapterDetails(chapter: chapter, path: path, status: status, open: open)
                            .transition(.opacity)
                    }
                }
                .padding(.top, Spacing.s)
            }
            .padding(.vertical, Spacing.m)
        }
    }

    private var numeralColor: Color {
        switch status {
        case .comingLater: Palette.textTertiary
        case .locked: Palette.textSecondary
        case .open, .passed, .needsReview: isCurrent ? Palette.textPrimary : Palette.textSecondary
        }
    }

    @ViewBuilder private var header: some View {
        if canExpand {
            Button(action: onToggle) {
                HStack(alignment: .firstTextBaseline) {
                    titleAndStatus
                    Spacer(minLength: Spacing.xs)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Palette.textTertiary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: HitTarget.minimum, alignment: .top)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(
                isExpanded
                    ? Text("Expanded", comment: "VoiceOver value of an expanded chapter")
                    : Text("Collapsed", comment: "VoiceOver value of a collapsed chapter"))
        } else {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                titleAndStatus
                if status == .locked, let skip = path.curriculum.examToSkip(to: chapter, progress: path.progress) {
                    Button {
                        open(.exam(skip))
                    } label: {
                        Text("Take the test to skip", comment: "Learn map: starts the exam that unlocks this chapter")
                    }
                    .buttonStyle(.textLink)
                    .frame(minHeight: HitTarget.minimum)
                }
            }
        }
    }

    private var titleAndStatus: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(chapter.localizedTitle)
                .textRole(isExpanded && canExpand ? .currentChapterTitle : .sheetTitle)
                .foregroundStyle(
                    status == .locked || status == .comingLater ? Palette.textSecondary : Palette.textPrimary
                )
                .multilineTextAlignment(.leading)
            statusLine
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            chapter.isIntroduction
                ? Text(chapter.localizedTitle)
                : Text(
                    "Chapter \(chapter.number): \(chapter.localizedTitle)", comment: "VoiceOver label of a chapter row")
        )
    }

    @ViewBuilder private var statusLine: some View {
        switch status {
        case .comingLater:
            Text("Coming later", comment: "Learn map: a chapter not in this version yet")
                .textRole(.footnote)
                .foregroundStyle(Palette.textTertiary)
        case .locked:
            Label {
                if path.curriculum.chapters.first(where: { $0.number == chapter.number - 1 })?.isIntroduction == true {
                    Text(
                        "Finish the introduction to unlock",
                        comment: "Learn map: chapter 1 is locked until the introduction is done")
                } else {
                    Text(
                        "Pass the chapter \(chapter.number - 1) exam to unlock",
                        comment: "Learn map: a locked chapter, e.g. 'Pass the chapter 1 exam to unlock'")
                }
            } icon: {
                Image(systemName: "lock")
            }
            .textRole(.footnote)
            .foregroundStyle(Palette.textSecondary)
        case .open where chapter.isIntroduction:
            Text(
                "\(path.playedRounds(of: chapter)) of \(path.scenarios.scenarios(inChapter: chapter.id).count) rounds played",
                comment: "Learn map: guided rounds played in the introduction, e.g. '3 of 11 rounds played'"
            )
            .textRole(.footnote)
            .foregroundStyle(Palette.textSecondary)
        case .open:
            Text(
                "\(path.milestoneProgress(of: chapter).formatted(.percent.precision(.fractionLength(0)))) of milestones",
                comment: "Learn map: milestone progress of the open chapter, e.g. '40 % of milestones'"
            )
            .textRole(.footnote)
            .foregroundStyle(Palette.textSecondary)
        case .passed, .needsReview:
            HStack(spacing: Spacing.xs) {
                Label {
                    Text("Passed", comment: "Learn map: the chapter's exam is passed")
                } icon: {
                    Image(systemName: "checkmark")
                }
                .textRole(.footnote)
                .foregroundStyle(Palette.accent)
                if status == .needsReview {
                    NeedsReviewBadge()
                }
            }
        }
    }
}

/// "Needs review" on a passed chapter not practised for a while or practised badly lately.
private struct NeedsReviewBadge: View {
    var body: some View {
        Text("Needs review", comment: "Learn map badge on a passed chapter")
            .textRole(.footnote)
            .fontWeight(.semibold)
            .foregroundStyle(Palette.warning)
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, 2)
            .background(Palette.warningSoft, in: .capsule)
    }
}

/// An expanded chapter: milestone segments and list, lessons, and the exam.
private struct ChapterDetails: View {
    @Environment(TrainingStore.self) private var training
    let chapter: Chapter
    let path: LearningPath
    let status: Curriculum.Status
    let open: (LearnDestination) -> Void

    /// The first milestone not reached: shown half filled.
    private var currentMilestone: Milestone? {
        chapter.milestones.first { !path.isReached($0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            if !chapter.milestones.isEmpty {
                segments
                milestones
            }
            introRounds
            lessons
            exam
        }
    }

    @ViewBuilder private var introRounds: some View {
        let rounds = path.scenarios.scenarios(inChapter: chapter.id)
        if chapter.isIntroduction && !rounds.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("Guided rounds", comment: "Learn map: heading above the introduction's rounds")
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                ForEach(rounds) { scenario in
                    Button {
                        open(.intro(scenario))
                    } label: {
                        IntroRoundRow(
                            scenario: scenario, played: path.progress.completedScenarios.contains(scenario.id))
                    }
                    .buttonStyle(.plain)
                }
                if status == .open {
                    Button {
                        // If saving fails the introduction stays open; the rounds are still there to play.
                        try? training.skipIntroduction(chapter.id)
                    } label: {
                        Text(
                            "I know how to play: skip", comment: "Learn map: passes the introduction without playing it"
                        )
                    }
                    .buttonStyle(.textLink)
                    .frame(minHeight: HitTarget.minimum)
                }
            }
        }
    }

    private var segments: some View {
        HStack(spacing: Spacing.xxs) {
            ForEach(chapter.milestones) { milestone in
                let fill = path.isReached(milestone) ? 1 : milestone.id == currentMilestone?.id ? 0.5 : 0
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Palette.fill)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(Palette.accent)
                                .frame(width: proxy.size.width * fill)
                        }
                    }
                    .frame(height: 6)
            }
        }
        .accessibilityHidden(true)
    }

    private var milestones: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(chapter.milestones) { milestone in
                let reached = path.isReached(milestone)
                let isCurrent = milestone.id == currentMilestone?.id
                Label {
                    Text(milestone.localizedTitle)
                        .foregroundStyle(reached || isCurrent ? Palette.textPrimary : Palette.textSecondary)
                } icon: {
                    Image(systemName: reached ? "checkmark" : isCurrent ? "circle.lefthalf.filled" : "circle")
                        .foregroundStyle(reached || isCurrent ? Palette.accent : Palette.textTertiary)
                }
                .textRole(.secondary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(milestone.localizedTitle))
                .accessibilityValue(milestoneValue(milestone, reached: reached))
            }
        }
    }

    private func milestoneValue(_ milestone: Milestone, reached: Bool) -> Text {
        if reached { return Text("Reached", comment: "VoiceOver value of a reached milestone") }
        let share = path.share(of: milestone).formatted(.percent.precision(.fractionLength(0)))
        return Text("\(share) of the way", comment: "VoiceOver value of a milestone, e.g. '60 % of the way'")
    }

    @ViewBuilder private var lessons: some View {
        let lessons = path.lessons.lessons(inChapter: chapter.id)
        if !lessons.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                if chapter.isIntroduction {
                    Text("Rulebook", comment: "Learn map: heading above the introduction's reference lessons")
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                        .accessibilityAddTraits(.isHeader)
                    Text(
                        "Optional. Read the rules again whenever you want, now or later.",
                        comment: "Learn map: under the Rulebook heading"
                    )
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textTertiary)
                } else {
                    Text("Lessons", comment: "Learn map: heading above a chapter's lessons")
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                        .accessibilityAddTraits(.isHeader)
                }
                ForEach(lessons) { lesson in
                    Button {
                        open(.lesson(lesson))
                    } label: {
                        LessonRow(lesson: lesson, seen: path.progress.seenLessons.contains(lesson.id))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder private var exam: some View {
        if chapter.exam != nil {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Button {
                    open(.exam(chapter))
                } label: {
                    if status == .open {
                        Text("Take the chapter \(chapter.number) exam", comment: "Learn map: starts the chapter exam")
                    } else {
                        Text("Retake the exam", comment: "Learn map: starts the exam of a passed chapter again")
                    }
                }
                .buttonStyle(.secondary)
                if status == .open {
                    Text(examHint)
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
    }

    private var examHint: String {
        if currentMilestone == nil {
            return String(
                localized: "Every milestone reached. Pass the exam to unlock the next chapter.",
                comment: "Learn map, under the exam button")
        }
        return String(
            localized: "Know this already? Pass the exam to skip ahead.",
            comment: "Learn map, under the exam button: test-out")
    }
}

private struct IntroRoundRow: View {
    let scenario: IntroScenario
    let played: Bool

    var body: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: played ? "checkmark.circle.fill" : "play.circle")
                .foregroundStyle(played ? Palette.accent : Palette.textSecondary)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(scenario.localizedTitle)
                .textRole(.body)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.textTertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: HitTarget.minimum)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(
            played
                ? Text("Played", comment: "VoiceOver value of a guided round played to the end")
                : Text("Not played yet", comment: "VoiceOver value of a guided round not played yet"))
    }
}

private struct LessonRow: View {
    let lesson: Lesson
    let seen: Bool

    var body: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: seen ? "checkmark.circle.fill" : "book")
                .foregroundStyle(seen ? Palette.accent : Palette.textSecondary)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(lesson.localizedTitle)
                .textRole(.body)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.textTertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: HitTarget.minimum)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(
            seen
                ? Text("Read", comment: "VoiceOver value of a lesson read to the end")
                : Text("Not read yet", comment: "VoiceOver value of an unread lesson"))
    }
}

#Preview("Chapter rows") {
    let path = LearningPath.preview(.previewChapter2, needingReview: ["basic-strategy"])
    ScrollView {
        VStack(spacing: 0) {
            ForEach(path.curriculum.chapters) { chapter in
                ChapterRow(
                    chapter: chapter, path: path, isCurrent: chapter.number == 2, isExpanded: chapter.number <= 2,
                    onToggle: {}, open: { _ in })
            }
        }
        .padding(.horizontal, Spacing.m)
    }
    .previewEnvironment()
}
