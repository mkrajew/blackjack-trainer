import Foundation

/// Leitner boxes and review spacing (D18 B1–B5).
public struct MasteryConfig: Hashable, Sendable, Codable {
    /// Days until an item in box 1, 2, … comes due again; the count is the highest box.
    public var intervalDays: [Int]
    /// An item in this box or higher counts as mastered.
    public var masteredBox: Int
    /// A missed item comes back after this many other questions.
    public var retryGap: ClosedRange<Int>

    public init(intervalDays: [Int], masteredBox: Int, retryGap: ClosedRange<Int>) {
        self.intervalDays = intervalDays
        self.masteredBox = masteredBox
        self.retryGap = retryGap
    }

    /// Boxes 0–5, mastered from box 3, intervals 1, 2, 4, 8 and 16 days, a missed item back after 3–5 others.
    public static let standard = MasteryConfig(intervalDays: [1, 2, 4, 8, 16], masteredBox: 3, retryGap: 3...5)

    public var maxBox: Int { intervalDays.count }

    /// Time until an item in this box comes due; box 0 is due at once.
    public func interval(forBox box: Int) -> TimeInterval {
        box == 0 ? 0 : TimeInterval(intervalDays[box - 1]) * 86_400
    }
}

/// What the user knows of one item.
public struct MasteryRecord: Hashable, Sendable, Codable {
    /// Right answers in a row, up to the highest box; a miss puts the item back in box 0 (D18 B1).
    public var box: Int
    public var lastAnswered: Date
    /// When the item should be asked again.
    public var due: Date
    public var answers: Int
    public var correctAnswers: Int

    public init(box: Int, lastAnswered: Date, due: Date, answers: Int, correctAnswers: Int) {
        self.box = box
        self.lastAnswered = lastAnswered
        self.due = due
        self.answers = answers
        self.correctAnswers = correctAnswers
    }
}

/// Mastery of every item the user has answered, keyed by item id. A plain value the app stores.
public struct MasteryBook: Hashable, Sendable, Codable {
    public private(set) var records: [String: MasteryRecord]

    public init(records: [String: MasteryRecord] = [:]) {
        self.records = records
    }

    public subscript(item: String) -> MasteryRecord? { records[item] }

    /// Adds an answer: a right one moves the item up a box even when it was not due yet (D18 B3), a wrong one
    /// puts it back in box 0.
    public mutating func record(_ item: String, correct: Bool, at date: Date, config: MasteryConfig = .standard) {
        let previous = records[item]
        let box = correct ? min((previous?.box ?? 0) + 1, config.maxBox) : 0
        records[item] = MasteryRecord(
            box: box,
            lastAnswered: date,
            due: date.addingTimeInterval(config.interval(forBox: box)),
            answers: (previous?.answers ?? 0) + 1,
            correctAnswers: (previous?.correctAnswers ?? 0) + (correct ? 1 : 0)
        )
    }

    /// Adds the answers of a finished session, in order.
    public mutating func record(_ answers: [AnswerRecord], config: MasteryConfig = .standard) {
        for answer in answers {
            record(answer.item, correct: answer.correct, at: answer.date, config: config)
        }
    }

    public func isMastered(_ item: String, config: MasteryConfig = .standard) -> Bool {
        (records[item]?.box ?? 0) >= config.masteredBox
    }

    public func masteredCount(of items: some Sequence<String>, config: MasteryConfig = .standard) -> Int {
        items.count { isMastered($0, config: config) }
    }

    /// Share of the items mastered, from 0 to 1; 0 for no items.
    public func masteredShare(of items: some Collection<String>, config: MasteryConfig = .standard) -> Double {
        items.isEmpty ? 0 : Double(masteredCount(of: items, config: config)) / Double(items.count)
    }

    /// Answered before and due by this date.
    public func isDue(_ item: String, at date: Date) -> Bool {
        records[item].map { $0.due <= date } ?? false
    }
}
