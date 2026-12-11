import BlackjackCore
import Foundation
import Testing
import TrainingKit

@Suite("Training stats")
struct TrainingStatsTests {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        calendar.firstWeekday = 2
        return calendar
    }

    static let chart = try! StrategyAdvisor(rules: .standard, countingSystem: nil).chart

    /// A day of December 2026 in Warsaw.
    func december(_ day: Int, hour: Int = 12) -> Date {
        Self.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func answer(
        _ item: String,
        drill: DrillKind = .strategyFlashcards,
        correct: Bool,
        timedOut: Bool = false,
        milliseconds: Int = 1_000,
        at date: Date
    ) -> AnswerRecord {
        AnswerRecord(
            drill: drill, item: item, correct: correct, timedOut: timedOut,
            responseTime: .milliseconds(milliseconds), level: 1, date: date)
    }

    @Test("Daily stats: accuracy and average time per day, timeouts left out of the time")
    func daily() {
        let records = [
            answer("a", correct: true, milliseconds: 1_000, at: december(9, hour: 23)),
            answer("b", correct: false, milliseconds: 3_000, at: december(9, hour: 1)),
            answer("c", correct: false, timedOut: true, milliseconds: 10_000, at: december(9, hour: 8)),
            answer("d", correct: true, milliseconds: 2_000, at: december(11)),
        ]
        let days = DayStats.daily(records, calendar: Self.calendar)
        #expect(days.map(\.date) == [december(9), december(11)].map(Self.calendar.startOfDay(for:)))
        #expect(days.map(\.answers) == [3, 1])
        #expect(days.map(\.correct) == [1, 1])
        #expect(abs(days[0].accuracy - 1.0 / 3.0) < 1e-9)
        #expect(days[0].averageResponseTime == .milliseconds(2_000))
        #expect(days[1].averageResponseTime == .milliseconds(2_000))

        let allTimedOut = DayStats.daily(
            [answer("a", correct: false, timedOut: true, at: december(1))], calendar: Self.calendar)
        #expect(allTimedOut[0].averageResponseTime == nil)
        #expect(allTimedOut[0].accuracy == 0)
        #expect(DayStats.daily([], calendar: Self.calendar).isEmpty)

        let total = DayStats(date: december(1), records: records)
        #expect(total.answers == 4)
        #expect(total.correct == 2)
        #expect(total.accuracy == 0.5)
        #expect(total.averageResponseTime == .milliseconds(2_000))
        #expect(DayStats(date: december(1), records: []).accuracy == 0)
    }

    @Test("Calendar: the month in weeks from the calendar's first weekday, with practised and today")
    func calendarMonth() {
        let days = [december(1), december(2, hour: 8), december(2, hour: 22), december(9), december(10)]
        let month = PracticeCalendar(days: days, month: december(20), today: december(10), calendar: Self.calendar)
        #expect(month.month == Self.calendar.startOfDay(for: december(1)))
        // 1 December 2026 is a Tuesday: one empty Monday, then 31 days, then three empty days.
        #expect(month.weeks.count == 5)
        #expect(month.weeks.allSatisfy { $0.count == 7 })
        #expect(month.weeks[0][0] == nil)
        #expect(month.weeks[0][1]?.number == 1)
        #expect(month.weeks[4][3]?.number == 31)
        #expect(month.weeks[4][4] == nil)
        let cells = month.weeks.joined().compactMap { $0 }
        #expect(cells.filter(\.practised).map(\.number) == [1, 2, 9, 10])
        #expect(cells.filter(\.isToday).map(\.number) == [10])
        #expect(cells.first { $0.number == 11 }?.isFuture == true)
        #expect(month.practiceDaysInMonth == 4)
        #expect(month.isCurrentMonth)
        #expect(month.isFirstMonth)

        var sunday = Self.calendar
        sunday.firstWeekday = 1
        let fromSunday = PracticeCalendar(days: [], month: december(1), today: december(10), calendar: sunday)
        #expect(fromSunday.weeks[0][2]?.number == 1)
    }

    @Test("Calendar: current, longest and total streak; first and current month")
    func streaks() {
        let days = [
            december(1), december(2), december(3), december(4),
            december(8), december(9), december(10, hour: 7), december(10, hour: 21),
        ]
        let calendar = PracticeCalendar(days: days, month: december(10), today: december(10), calendar: Self.calendar)
        #expect(calendar.currentStreak == 3)
        #expect(calendar.longestStreak == 4)
        #expect(calendar.practiceDays == 7)

        let november = Self.calendar.date(byAdding: .month, value: -1, to: december(10))!
        let earlier = PracticeCalendar(days: days, month: november, today: december(10), calendar: Self.calendar)
        #expect(earlier.isFirstMonth)
        #expect(!earlier.isCurrentMonth)
        #expect(earlier.practiceDaysInMonth == 0)

        let later = PracticeCalendar(
            days: [Self.calendar.date(byAdding: .month, value: -2, to: december(10))!],
            month: december(10), today: december(10), calendar: Self.calendar)
        #expect(!later.isFirstMonth)

        let empty = PracticeCalendar(days: [], month: december(10), today: december(10), calendar: Self.calendar)
        #expect(empty.longestStreak == 0)
        #expect(empty.currentStreak == 0)
        #expect(empty.isFirstMonth)
    }

    @Test("Calendar: a streak across a daylight saving change")
    func streakAcrossDST() {
        let days = (20...28).map {
            Self.calendar.date(from: DateComponents(year: 2026, month: 10, day: $0, hour: 9))!
        }
        let calendar = PracticeCalendar(days: days, month: days[0], today: days[8], calendar: Self.calendar)
        #expect(calendar.longestStreak == 9)
        #expect(calendar.currentStreak == 9)
    }

    @Test("Heatmap: levels from the error rate")
    func levels() {
        typealias Level = StrategyHeatmap.Level
        func cell(_ answers: Int, _ mistakes: Int) -> Level {
            StrategyHeatmap.Cell(code: .hit, answers: answers, mistakes: mistakes).level
        }
        #expect(cell(0, 0) == .untrained)
        #expect(cell(10, 0) == .none)
        #expect(cell(10, 1) == .low)
        #expect(cell(20, 3) == .medium)  // exactly 15 %
        #expect(cell(10, 3) == .medium)
        #expect(cell(20, 7) == .high)  // exactly 35 %
        #expect(cell(1, 1) == .high)
        #expect(Level.untrained < .none && Level.medium < .high)
    }

    @Test("Heatmap: the chart's rows and codes, counts of the latest answers per situation")
    func heatmap() {
        var records: [AnswerRecord] = []
        // Hard 16 against ten: 12 answers, the first 4 wrong; only the latest 10 count, so 2 mistakes.
        for index in 0..<12 {
            records.append(
                answer("hard-16-vs-T", correct: index >= 4, at: december(1).addingTimeInterval(Double(index))))
        }
        records.append(answer("soft-18-vs-9", correct: false, at: december(2)))
        records.append(answer("pair-8-vs-A", correct: true, at: december(2)))
        // Other drills and unknown items are ignored.
        records.append(answer("hard-16-vs-T", drill: .rulesQuiz, correct: false, at: december(3)))
        records.append(answer("hard-21-vs-2", correct: false, at: december(3)))

        let heatmap = StrategyHeatmap(chart: Self.chart, records: records)
        #expect(heatmap.columns == StrategyChart.dealerColumns)
        #expect(heatmap.hard.map(\.row) == StrategySituation.hardTotals.map(StrategyChart.Row.hard))
        #expect(heatmap.soft.map(\.row) == StrategySituation.softTotals.map(StrategyChart.Row.soft))
        #expect(heatmap.pairs.count == 10)
        #expect(heatmap.rows.count == 33)
        for row in heatmap.rows {
            #expect(row.cells.map(\.code) == heatmap.columns.map { Self.chart.code(row.row, dealer: $0) })
        }

        let hard16 = heatmap.hard.first { $0.row == .hard(16) }!.cells[8]
        #expect(hard16.answers == 10)
        #expect(hard16.mistakes == 2)
        #expect(hard16.errorRate == 0.2)
        #expect(hard16.level == .medium)

        let soft18 = heatmap.soft.first { $0.row == .soft(18) }!.cells[7]
        #expect(soft18.level == .high)
        let pair8 = heatmap.pairs.first { $0.row == .pair(.eight) }!.cells[9]
        #expect(pair8.level == .none)
        #expect(heatmap.hard[0].cells[0].level == .untrained)
        #expect(heatmap.hard[0].cells[0].errorRate == nil)
        #expect(heatmap.trainedCount == 3)

        let weakest = heatmap.weakest(5)
        #expect(weakest.map(\.row) == [.soft(18), .hard(16)])
        #expect(weakest.map(\.dealer) == [.nine, .ten])
    }

    @Test("Heatmap: ties ordered by mistakes, then chart order")
    func weakestOrder() {
        let records = [
            answer("pair-2-vs-2", correct: false, at: december(1)),
            answer("hard-12-vs-3", correct: false, at: december(1)),
            answer("hard-9-vs-2", correct: false, at: december(1)),
            answer("hard-9-vs-2", correct: false, at: december(2)),
        ]
        let weakest = StrategyHeatmap(chart: Self.chart, records: records).weakest(2)
        #expect(weakest.map(\.row) == [.hard(9), .hard(12)])
    }
}
