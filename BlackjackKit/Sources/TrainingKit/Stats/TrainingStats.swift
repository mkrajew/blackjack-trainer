import BlackjackCore
import Foundation

/// Accuracy and answer time of one day, for the Stats charts.
public struct DayStats: Hashable, Sendable, Identifiable {
    /// The start of the day.
    public var date: Date
    public var answers: Int
    public var correct: Int
    /// Average time of the answers given in time, or `nil` when every answer timed out.
    public var averageResponseTime: Duration?

    public var id: Date { date }

    /// Share of right answers, 0–1.
    public var accuracy: Double { answers == 0 ? 0 : Double(correct) / Double(answers) }

    public init(date: Date, answers: Int, correct: Int, averageResponseTime: Duration?) {
        self.date = date
        self.answers = answers
        self.correct = correct
        self.averageResponseTime = averageResponseTime
    }

    /// The stats of `records`, filed under `date` (e.g. the first day of a period for its totals).
    public init(date: Date, records: [AnswerRecord]) {
        let inTime = records.filter { !$0.timedOut }
        self.date = date
        answers = records.count
        correct = records.count { $0.correct }
        averageResponseTime =
            inTime.isEmpty ? nil : inTime.reduce(Duration.zero) { $0 + $1.responseTime } / inTime.count
    }

    /// Groups answers by their day in `calendar`, oldest day first. Days without answers are left out.
    public static func daily(_ records: [AnswerRecord], calendar: Calendar) -> [DayStats] {
        let byDay = Dictionary(grouping: records) { calendar.startOfDay(for: $0.date) }
        return byDay.keys.sorted().map { DayStats(date: $0, records: byDay[$0]!) }
    }
}

/// The practice calendar on the Stats tab: one month of days with practice, the current and the longest streak.
public struct PracticeCalendar: Hashable, Sendable {
    public struct Day: Hashable, Sendable, Identifiable {
        /// The start of the day.
        public var date: Date
        /// Day of the month, from 1.
        public var number: Int
        public var practised: Bool
        public var isToday: Bool
        public var isFuture: Bool

        public var id: Date { date }
    }

    /// The start of the month shown.
    public let month: Date
    /// The month in weeks of seven, in the calendar's week order; `nil` for the days of the neighbouring months.
    public let weeks: [[Day?]]
    /// Days in a row with practice up to today, as on the Learn map (``PracticeStreak``).
    public let currentStreak: Int
    /// The longest run of days in a row with practice, ever.
    public let longestStreak: Int
    /// Days with practice, ever.
    public let practiceDays: Int
    /// Days with practice in the month shown.
    public let practiceDaysInMonth: Int
    /// The month holds the first day with practice or an earlier one, so there is nothing before it.
    public let isFirstMonth: Bool
    /// The month holds today or a later day.
    public let isCurrentMonth: Bool

    /// - Parameters:
    ///   - days: Any dates on the days the user practised; only their day in `calendar` counts.
    ///   - month: Any date in the month to show.
    public init(days: [Date], month: Date, today: Date, calendar: Calendar) {
        let practised = Set(days.map { calendar.startOfDay(for: $0) })
        let todayStart = calendar.startOfDay(for: today)
        let interval = calendar.dateInterval(of: .month, for: month)!
        self.month = interval.start

        var cells: [Day?] = []
        let weekday = calendar.component(.weekday, from: interval.start)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        cells.append(contentsOf: Array(repeating: nil, count: leading))
        var date = interval.start
        while date < interval.end {
            cells.append(
                Day(
                    date: date,
                    number: calendar.component(.day, from: date),
                    practised: practised.contains(date),
                    isToday: date == todayStart,
                    isFuture: date > todayStart
                ))
            date = calendar.date(byAdding: .day, value: 1, to: date)!
        }
        cells.append(contentsOf: Array(repeating: nil, count: (7 - cells.count % 7) % 7))
        weeks = stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<$0 + 7]) }

        currentStreak = PracticeStreak(days: Array(practised), today: today, calendar: calendar).length
        longestStreak = Self.longestRun(of: practised, calendar: calendar)
        practiceDays = practised.count
        practiceDaysInMonth = practised.count { interval.contains($0) && $0 < interval.end }
        isFirstMonth = practised.min().map { $0 >= interval.start } ?? true
        isCurrentMonth = todayStart < interval.end
    }

    private static func longestRun(of days: Set<Date>, calendar: Calendar) -> Int {
        var longest = 0
        var run = 0
        var previous: Date?
        for day in days.sorted() {
            if let previous, calendar.date(byAdding: .day, value: 1, to: previous) == day {
                run += 1
            } else {
                run = 1
            }
            longest = max(longest, run)
            previous = day
        }
        return longest
    }
}

/// The strategy chart of the user's rules, each situation with how often the flashcards were answered wrong.
///
/// Counts the latest ``recentAnswers`` answers of each situation, so a hand that was learned stops looking red.
/// Practice and exam answers both count; answers of situations the chart does not have (other rules) are ignored.
public struct StrategyHeatmap: Hashable, Sendable {
    /// How often a situation is answered wrong.
    public enum Level: Int, CaseIterable, Comparable, Hashable, Sendable {
        /// Never asked.
        case untrained
        /// Right every time.
        case none
        /// Wrong in less than 15 % of answers.
        case low
        /// Wrong in 15–35 % of answers.
        case medium
        /// Wrong in 35 % of answers or more.
        case high

        public static let lowLimit = 0.15
        public static let highLimit = 0.35

        init(answers: Int, mistakes: Int) {
            guard answers > 0 else {
                self = .untrained
                return
            }
            let rate = Double(mistakes) / Double(answers)
            self =
                switch rate {
                case 0: .none
                case ..<Self.lowLimit: .low
                case ..<Self.highLimit: .medium
                default: .high
                }
        }

        public static func < (lhs: Level, rhs: Level) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    public struct Cell: Hashable, Sendable {
        public var code: StrategyChart.Code
        public var answers: Int
        /// Wrong or too late.
        public var mistakes: Int

        public init(code: StrategyChart.Code, answers: Int, mistakes: Int) {
            self.code = code
            self.answers = answers
            self.mistakes = mistakes
        }

        /// Share of wrong answers, or `nil` when never asked.
        public var errorRate: Double? { answers == 0 ? nil : Double(mistakes) / Double(answers) }
        public var level: Level { Level(answers: answers, mistakes: mistakes) }
    }

    public struct Row: Hashable, Sendable {
        public var row: StrategyChart.Row
        /// One cell per dealer column, in ``StrategyHeatmap/columns`` order.
        public var cells: [Cell]
    }

    /// Answers per situation that count.
    public static let recentAnswers = 10

    /// Dealer up cards, 2–9, ten, ace.
    public let columns: [Rank]
    /// The rows of one part of the chart, as the flashcards ask them (``StrategySituation``).
    public let hard: [Row]
    public let soft: [Row]
    public let pairs: [Row]

    /// - Parameter records: Answers of any drills, oldest first; only strategy flashcards count.
    public init(chart: StrategyChart, records: [AnswerRecord]) {
        var recent: [String: [Bool]] = [:]
        for record in records where record.drill == .strategyFlashcards {
            recent[record.item, default: []].append(record.correct)
        }
        let columns = StrategyChart.dealerColumns
        self.columns = columns

        func row(_ row: StrategyChart.Row) -> Row {
            Row(
                row: row,
                cells: columns.map { dealer in
                    let id = StrategySituation(row: row, dealer: dealer, category: .hard).id
                    let answers = (recent[id] ?? []).suffix(Self.recentAnswers)
                    return Cell(
                        code: chart.code(row, dealer: dealer),
                        answers: answers.count,
                        mistakes: answers.count { !$0 }
                    )
                }
            )
        }
        hard = StrategySituation.hardTotals.map { row(.hard($0)) }
        soft = StrategySituation.softTotals.map { row(.soft($0)) }
        pairs = StrategyChart.allRows.filter { if case .pair = $0 { true } else { false } }.map(row)
    }

    /// Every row, hard, soft, then pairs.
    public var rows: [Row] { hard + soft + pairs }

    /// The situations asked at least once.
    public var trainedCount: Int { rows.reduce(0) { $0 + $1.cells.count { $0.answers > 0 } } }

    /// The situations answered wrong most often: highest error rate first, then most mistakes, then chart order.
    public func weakest(_ count: Int) -> [(row: StrategyChart.Row, dealer: Rank, cell: Cell)] {
        let all = rows.flatMap { row in
            zip(columns, row.cells).map { (row: row.row, dealer: $0, cell: $1) }
        }
        let wrong = all.enumerated().filter { $0.element.cell.mistakes > 0 }
        return wrong.sorted { lhs, rhs in
            let left = lhs.element.cell
            let right = rhs.element.cell
            if left.errorRate != right.errorRate { return left.errorRate! > right.errorRate! }
            if left.mistakes != right.mistakes { return left.mistakes > right.mistakes }
            return lhs.offset < rhs.offset
        }
        .prefix(count).map(\.element)
    }
}
