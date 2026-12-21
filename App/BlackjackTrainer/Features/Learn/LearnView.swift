import DesignSystem
import SwiftUI
import TrainingKit

/// Learn tab: the day streak, the week strip and the chapter map (docs/DESIGN.md, Learn). Lessons, practice and
/// exams open through `open`, which the root presents as full-screen covers.
struct LearnView: View {
    let open: (LearnDestination) -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(TrainingStore.self) private var training

    var body: some View {
        NavigationStack {
            Group {
                if let path = LearningPath(
                    training: training, rules: settings.rules, unlocksAllChapters: settings.unlocksAllChapters)
                {
                    LearnMap(path: path, open: open)
                } else {
                    ContentUnavailableView(
                        "Learning path not available",
                        systemImage: "map",
                        description: Text("The chapters could not be loaded.", comment: "Learn tab error"))
                }
            }
            .background(Palette.background)
            .navigationTitle("Learn")
            .settingsToolbarButton()
        }
    }
}

/// The streak and the chapters, from a worked-out path.
struct LearnMap: View {
    let path: LearningPath
    let open: (LearnDestination) -> Void

    /// Chapters the user expanded or collapsed by hand; the current chapter starts expanded.
    @State private var toggled: Set<String> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                StreakHeader(streak: path.streak)
                VStack(spacing: 0) {
                    ForEach(path.curriculum.chapters) { chapter in
                        ChapterRow(
                            chapter: chapter,
                            path: path,
                            isCurrent: chapter.id == path.currentChapter?.id,
                            isExpanded: isExpanded(chapter),
                            onToggle: { toggle(chapter) },
                            open: open
                        )
                    }
                }
            }
            .padding(.horizontal, Spacing.m)
            .padding(.bottom, Spacing.xl)
        }
        .animation(Motion.standard, value: toggled)
    }

    private func isExpanded(_ chapter: Chapter) -> Bool {
        let byDefault = chapter.id == path.currentChapter?.id
        return byDefault != toggled.contains(chapter.id)
    }

    private func toggle(_ chapter: Chapter) {
        if toggled.contains(chapter.id) {
            toggled.remove(chapter.id)
        } else {
            toggled.insert(chapter.id)
        }
    }
}

// MARK: - Streak

private struct StreakHeader: View {
    let streak: PracticeStreak

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    title
                    Spacer(minLength: Spacing.s)
                    hint
                }
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    title
                    hint
                }
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 0) {
                ForEach(streak.week) { day in
                    DayCell(day: day)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.top, Spacing.xs)
    }

    private var title: some View {
        Group {
            if streak.length > 0 {
                Text(
                    "\(streak.length)-day streak",
                    comment: "Learn map: days in a row with practice, e.g. '12-day streak'")
            } else {
                Text("No streak yet", comment: "Learn map: no practice yesterday or today")
            }
        }
        .textRole(.sheetTitle)
        .foregroundStyle(Palette.textPrimary)
    }

    private var hint: some View {
        Group {
            if streak.practisedToday {
                Text("Done for today", comment: "Learn map, next to the streak: the user practised today")
            } else if streak.length > 0 {
                Text("Practice today to keep it", comment: "Learn map, next to the streak")
            } else {
                Text("Practice today to start one", comment: "Learn map, next to 'No streak yet'")
            }
        }
        .textRole(.footnote)
        .foregroundStyle(Palette.textSecondary)
    }
}

private struct DayCell: View {
    let day: PracticeStreak.Day

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            Text(day.date, format: .dateTime.weekday(.narrow))
                .textRole(.caption)
                .foregroundStyle(day.isToday ? Palette.textPrimary : Palette.textSecondary)
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(day.practised ? Palette.textPrimary : Palette.surface)
                .overlay {
                    if !day.practised {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Palette.separator, lineWidth: 1)
                    }
                }
                .frame(width: 30, height: 30)
                .overlay {
                    if day.isToday {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(Palette.accent, lineWidth: 2)
                            .padding(-4)
                    }
                }
                .padding(4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private var label: Text {
        let weekday = day.date.formatted(.dateTime.weekday(.wide))
        if day.isToday {
            return day.practised
                ? Text("Today, practiced", comment: "Week strip cell for VoiceOver")
                : Text("Today, not practiced yet", comment: "Week strip cell for VoiceOver")
        }
        if day.isFuture { return Text(weekday) }
        return day.practised
            ? Text("\(weekday), practiced", comment: "Week strip cell for VoiceOver, e.g. 'Monday, practiced'")
            : Text("\(weekday), no practice", comment: "Week strip cell for VoiceOver, e.g. 'Monday, no practice'")
    }
}

// MARK: - Previews

#Preview("Chapter 1 in progress") {
    NavigationStack {
        LearnMap(path: .preview(.previewChapter1), open: { _ in })
            .navigationTitle("Learn")
    }
    .previewEnvironment()
}

#Preview("Introduction half played") {
    NavigationStack {
        LearnMap(path: .preview(.previewIntro), open: { _ in })
            .navigationTitle("Learn")
    }
    .previewEnvironment()
}

#Preview("New user, no streak") {
    NavigationStack {
        LearnMap(path: .preview(LearnerProgress(), practiceDays: []), open: { _ in })
            .navigationTitle("Learn")
    }
    .previewEnvironment()
}

#Preview("Chapter 1 passed, chapter 2 open, dark") {
    NavigationStack {
        LearnMap(path: .preview(.previewChapter2), open: { _ in })
            .navigationTitle("Learn")
    }
    .previewEnvironment()
    .preferredColorScheme(.dark)
}

#Preview("Chapter 1 needs review") {
    NavigationStack {
        LearnMap(path: .preview(.previewChapter2, needingReview: ["basic-strategy"]), open: { _ in })
            .navigationTitle("Learn")
    }
    .previewEnvironment()
}

#Preview("Learn tab") {
    LearnView(open: { _ in })
        .previewEnvironment()
}
