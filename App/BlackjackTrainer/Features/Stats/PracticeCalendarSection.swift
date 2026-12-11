import DesignSystem
import SwiftUI
import TrainingKit

/// The streaks and a month calendar of the days with practice, with buttons for the other months.
struct PracticeCalendarSection: View {
    /// Days with at least one finished session.
    let days: [Date]
    var now: Date = .now

    /// Months back from the current one.
    @State private var monthsBack = 0
    @Environment(\.calendar) private var calendar

    var body: some View {
        let month = PracticeCalendar(
            days: days,
            month: calendar.date(byAdding: .month, value: -monthsBack, to: now)!,
            today: now,
            calendar: calendar
        )
        VStack(alignment: .leading, spacing: Spacing.m) {
            StatsSectionHeader(
                title: Text("Practice calendar", comment: "Stats tab: title of the streak calendar"))
            StatTiles {
                StatTile(
                    value: month.currentStreak.formatted(),
                    label: String(localized: "Current streak", comment: "Stats tab stat: days in a row up to today"))
                StatTile(
                    value: month.longestStreak.formatted(),
                    label: String(localized: "Longest streak", comment: "Stats tab stat: most days in a row ever"))
                StatTile(
                    value: month.practiceDays.formatted(),
                    label: String(localized: "Days practised", comment: "Stats tab stat: days with practice ever"))
            }
            MonthHeader(
                month: month,
                onPrevious: { monthsBack += 1 },
                onNext: { monthsBack -= 1 }
            )
            MonthGrid(month: month)
        }
        .animation(Motion.standard, value: monthsBack)
    }
}

private struct MonthHeader: View {
    let month: PracticeCalendar
    let onPrevious: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack {
            Button(action: onPrevious) {
                Image(systemName: "chevron.left")
                    .frame(minWidth: HitTarget.minimum, minHeight: HitTarget.minimum)
            }
            .disabled(month.isFirstMonth)
            .accessibilityLabel(Text("Previous month", comment: "Stats calendar button"))
            Spacer()
            VStack(spacing: 0) {
                Text(month.month, format: .dateTime.month(.wide).year())
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.textPrimary)
                Text(
                    "Days practised: \(month.practiceDaysInMonth)",
                    comment: "Stats calendar: days with practice in the month shown, e.g. 'Days practised: 12'"
                )
                .textRole(.footnote)
                .foregroundStyle(Palette.textSecondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            Spacer()
            Button(action: onNext) {
                Image(systemName: "chevron.right")
                    .frame(minWidth: HitTarget.minimum, minHeight: HitTarget.minimum)
            }
            .disabled(month.isCurrentMonth)
            .accessibilityLabel(Text("Next month", comment: "Stats calendar button"))
        }
        .font(.body.weight(.semibold))
        .tint(Palette.accent)
    }
}

private struct MonthGrid: View {
    let month: PracticeCalendar
    @Environment(\.calendar) private var calendar

    /// Very short weekday names in the calendar's week order.
    private var weekdays: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    var body: some View {
        Grid(horizontalSpacing: Spacing.xxs, verticalSpacing: Spacing.xxs) {
            GridRow {
                ForEach(weekdays.indices, id: \.self) { index in
                    Text(verbatim: weekdays[index])
                        .textRole(.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            ForEach(month.weeks.indices, id: \.self) { week in
                GridRow {
                    ForEach(0..<7, id: \.self) { index in
                        if let day = month.weeks[week][index] {
                            DayCell(day: day)
                        } else {
                            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                        }
                    }
                }
            }
        }
    }
}

private struct DayCell: View {
    let day: PracticeCalendar.Day

    var body: some View {
        Text(day.number.formatted())
            .textRole(.footnote)
            .monospacedDigit()
            .fontWeight(day.practised || day.isToday ? .semibold : .regular)
            .foregroundStyle(foreground)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background {
                if day.practised {
                    Circle().fill(Palette.accent)
                } else if day.isToday {
                    Circle().strokeBorder(Palette.accent, lineWidth: 2)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide).month(.wide).day()))
            .accessibilityValue(value)
    }

    private var foreground: Color {
        if day.practised { return Palette.onAccent }
        if day.isToday { return Palette.accent }
        return day.isFuture ? Palette.textSecondary : Palette.textPrimary
    }

    private var value: Text {
        switch (day.practised, day.isToday) {
        case (true, true): Text("Today, practised", comment: "VoiceOver: today in the practice calendar")
        case (false, true): Text("Today, not practised yet", comment: "VoiceOver: today in the practice calendar")
        case (true, false): Text("Practised", comment: "VoiceOver: a day with practice in the calendar")
        case (false, false): Text("No practice", comment: "VoiceOver: a day without practice in the calendar")
        }
    }
}

#Preview("Practice calendar") {
    let calendar = Calendar.current
    let days = [0, 1, 2, 4, 5, 6, 7, 8, 12, 15, 16, 30, 31, 33].map {
        calendar.date(byAdding: .day, value: -$0, to: .now)!
    }
    ScrollView {
        PracticeCalendarSection(days: days)
            .padding(Spacing.m)
    }
    .background(Palette.background)
}
