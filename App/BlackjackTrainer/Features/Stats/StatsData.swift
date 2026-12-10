import BlackjackCore
import Foundation
import TrainingKit

/// What the Stats tab shows, worked out by TrainingKit from the answers in the store (D19).
struct StatsData {
    /// One chapter's accuracy and answer time over the last ``StatsData/dayCount`` days.
    struct ChapterProgress: Identifiable {
        let chapter: Chapter
        /// Days with answers, oldest first.
        let days: [DayStats]
        /// Every answer of the period together.
        let total: DayStats

        var id: String { chapter.id }
    }

    /// Days the progress charts cover, today included.
    static let dayCount = 30

    /// Chapters with drills, in path order.
    let chapters: [ChapterProgress]
    /// Days with at least one finished session.
    let practiceDays: [Date]
    /// The strategy chart of the user's rules with the flashcard mistakes; `nil` when the rules have no chart.
    let heatmap: StrategyHeatmap?
    /// The first day the charts cover.
    let start: Date
    /// The end of today: the charts' last day ends here.
    let end: Date

    /// No session finished yet: the tab shows its empty state.
    var isEmpty: Bool { practiceDays.isEmpty }

    /// Reads the answers from the store; `nil` when the shipped chapters cannot be loaded.
    @MainActor
    init?(training: TrainingStore, rules: RuleSet, now: Date = .now, calendar: Calendar = .current) {
        guard let curriculum = Self.curriculum else { return nil }
        // Reading the progress makes the tab follow every recorded session.
        _ = training.progress
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: 1 - Self.dayCount, to: today)!
        let chapters = curriculum.chapters.filter { $0.isAvailable && !$0.drills.isEmpty }
        let progress = chapters.map { chapter in
            let records = (try? training.answers(for: Set(chapter.drills), since: start)) ?? []
            return ChapterProgress(
                chapter: chapter,
                days: DayStats.daily(records, calendar: calendar),
                total: DayStats(date: start, records: records)
            )
        }
        let heatmap = (try? StrategyChart.builtIn(for: rules)).map { chart in
            StrategyHeatmap(
                chart: chart, records: (try? training.answers(for: [.strategyFlashcards], since: nil)) ?? [])
        }
        self.init(
            chapters: progress,
            practiceDays: (try? training.practiceDays(calendar: calendar)) ?? [],
            heatmap: heatmap,
            start: start,
            end: calendar.date(byAdding: .day, value: 1, to: today)!
        )
    }

    init(chapters: [ChapterProgress], practiceDays: [Date], heatmap: StrategyHeatmap?, start: Date, end: Date) {
        self.chapters = chapters
        self.practiceDays = practiceDays
        self.heatmap = heatmap
        self.start = start
        self.end = end
    }

    private static let curriculum = try? Curriculum.builtIn()
}
