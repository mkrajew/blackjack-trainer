import Charts
import DesignSystem
import SwiftUI
import TrainingKit

/// Accuracy and average answer time per day for one chapter, with a picker for the chapter.
struct ChapterProgressSection: View {
    let chapters: [StatsData.ChapterProgress]
    /// The first day and the end of the last day the charts cover.
    let start: Date
    let end: Date

    @State private var selection: String?

    private var shown: StatsData.ChapterProgress? {
        chapters.first { $0.id == selection } ?? chapters.first { $0.total.answers > 0 } ?? chapters.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            StatsSectionHeader(
                title: Text("Progress", comment: "Stats tab: title of the accuracy and answer time charts"),
                subtitle: Text(
                    "Last \(StatsData.dayCount) days",
                    comment: "Stats tab: the period the charts cover, e.g. 'Last 30 days'"
                )
            )
            if chapters.count > 1 {
                Picker(
                    String(localized: "Chapter", comment: "Stats tab: picker of the chapter the charts show"),
                    selection: Binding(get: { shown?.id }, set: { selection = $0 })
                ) {
                    ForEach(chapters) { progress in
                        Text(progress.chapter.localizedTitle).tag(Optional(progress.id))
                    }
                }
                .pickerStyle(.segmented)
            }
            if let shown {
                if shown.total.answers == 0 {
                    Text(
                        "No answers in this chapter in the last \(StatsData.dayCount) days.",
                        comment: "Stats tab: a chapter without answers in the charts' period, e.g. 'last 30 days'"
                    )
                    .textRole(.callout)
                    .foregroundStyle(Palette.textSecondary)
                } else {
                    totals(shown.total)
                    AccuracyChart(days: shown.days, start: start, end: end)
                    AnswerTimeChart(days: shown.days, start: start, end: end)
                }
            }
        }
    }

    private func totals(_ total: DayStats) -> some View {
        StatTiles {
            StatTile(
                value: total.accuracy.formatted(.percent.precision(.fractionLength(0))),
                label: String(localized: "Accuracy", comment: "Stats tab stat: share of right answers"))
            StatTile(
                value: total.averageResponseTime.map(formattedAnswerTime) ?? "–",
                label: String(localized: "Average answer time", comment: "Stats tab stat"))
            StatTile(
                value: total.answers.formatted(),
                label: String(localized: "Answers", comment: "Stats tab stat: questions answered in the period"))
        }
    }
}

/// "1.8 s": an answer time with one decimal.
func formattedAnswerTime(_ duration: Duration) -> String {
    duration.formatted(.units(allowed: [.seconds], width: .narrow, fractionalPart: .show(length: 1)))
}

extension Duration {
    /// The duration in seconds, for a chart axis.
    var chartSeconds: Double {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}

/// Share of right answers per day: a line with a point on every day with answers.
struct AccuracyChart: View {
    let days: [DayStats]
    let start: Date
    let end: Date

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Accuracy", comment: "Stats tab: title of the accuracy chart")
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
            Chart(days) { day in
                LineMark(
                    x: .value(String(localized: "Day", comment: "Stats chart axis"), day.date, unit: .day),
                    y: .value(String(localized: "Accuracy", comment: "Stats chart axis"), day.accuracy)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(Palette.accent)
                PointMark(
                    x: .value(String(localized: "Day", comment: "Stats chart axis"), day.date, unit: .day),
                    y: .value(String(localized: "Accuracy", comment: "Stats chart axis"), day.accuracy)
                )
                .foregroundStyle(Palette.accent)
                .accessibilityLabel(Text(day.date, format: .dateTime.month(.wide).day()))
                .accessibilityValue(
                    Text(
                        "\(day.accuracy.formatted(.percent.precision(.fractionLength(0)))), \(day.answers) answered",
                        comment: "VoiceOver value of a day in the accuracy chart, e.g. '85%, 20 answered'"))
            }
            .chartXScale(domain: start...end)
            .chartYScale(domain: 0...1)
            .chartYAxis {
                AxisMarks(values: [0, 0.5, 1]) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: FloatingPointFormatStyle<Double>.Percent().precision(.fractionLength(0)))
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .frame(height: 160)
        }
    }
}

/// Average answer time per day, in seconds, as bars.
struct AnswerTimeChart: View {
    let days: [DayStats]
    let start: Date
    let end: Date

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Average answer time", comment: "Stats tab: title of the answer time chart")
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
            Chart(days.filter { $0.averageResponseTime != nil }) { day in
                let time = day.averageResponseTime!
                BarMark(
                    x: .value(String(localized: "Day", comment: "Stats chart axis"), day.date, unit: .day),
                    y: .value(String(localized: "Seconds", comment: "Stats chart axis"), time.chartSeconds)
                )
                .foregroundStyle(Palette.accent)
                .accessibilityLabel(Text(day.date, format: .dateTime.month(.wide).day()))
                .accessibilityValue(formattedAnswerTime(time))
            }
            .chartXScale(domain: start...end)
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let seconds = value.as(Double.self) {
                            Text(formattedAnswerTime(.milliseconds(Int(seconds * 1_000))))
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .frame(height: 140)
        }
    }
}

#Preview("Progress charts") {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    let days = [27, 25, 20, 13, 12, 9, 6, 5, 3, 2, 0].enumerated().map { index, daysAgo in
        DayStats(
            date: calendar.date(byAdding: .day, value: -daysAgo, to: today)!,
            answers: 20,
            correct: min(20, 12 + index),
            averageResponseTime: .milliseconds(3_200 - 140 * index)
        )
    }
    let start = calendar.date(byAdding: .day, value: 1 - StatsData.dayCount, to: today)!
    let end = calendar.date(byAdding: .day, value: 1, to: today)!
    ScrollView {
        VStack(alignment: .leading, spacing: Spacing.l) {
            AccuracyChart(days: days, start: start, end: end)
            AnswerTimeChart(days: days, start: start, end: end)
        }
        .padding(Spacing.m)
    }
    .background(Palette.background)
}
