import Foundation

/// One answered (or missed) question: what the app stores for statistics, mastery and chapter progress.
public struct AnswerRecord: Hashable, Sendable, Codable {
    public var drill: DrillKind
    /// The item the question trained (``DrillPrompt/item``).
    public var item: String
    public var correct: Bool
    /// No answer within the time limit: none at all, or one that came too late. Always wrong (D18 A3).
    public var timedOut: Bool
    /// Time to answer. For a ``TimeLimit/Start/firstCard`` question, the time since the first card.
    public var responseTime: Duration
    public var level: Int
    public var date: Date

    public init(
        drill: DrillKind,
        item: String,
        correct: Bool,
        timedOut: Bool = false,
        responseTime: Duration,
        level: Int,
        date: Date
    ) {
        self.drill = drill
        self.item = item
        self.correct = correct
        self.timedOut = timedOut
        self.responseTime = responseTime
        self.level = level
        self.date = date
    }
}

/// What a finished session reports.
public struct SessionSummary: Hashable, Sendable, Codable {
    public var drill: DrillKind
    public var records: [AnswerRecord]
    public var startLevel: Int
    public var endLevel: Int
    /// The adaptive controller's state to store for the next session; `nil` for a session without adaptation
    /// (an exam).
    public var adaptiveState: AdaptiveController.State?
    /// The user ended the session before its last question.
    public var endedEarly: Bool

    public init(
        drill: DrillKind,
        records: [AnswerRecord],
        startLevel: Int,
        endLevel: Int,
        adaptiveState: AdaptiveController.State? = nil,
        endedEarly: Bool = false
    ) {
        self.drill = drill
        self.records = records
        self.startLevel = startLevel
        self.endLevel = endLevel
        self.adaptiveState = adaptiveState
        self.endedEarly = endedEarly
    }

    public var correctCount: Int { records.count { $0.correct } }

    /// Share of right answers, or `nil` when nothing was answered.
    public var accuracy: Double? {
        records.isEmpty ? nil : Double(correctCount) / Double(records.count)
    }

    /// Average time of the answers given in time, or `nil` when there are none.
    public var averageResponseTime: Duration? {
        let answered = records.filter { !$0.timedOut }
        guard !answered.isEmpty else { return nil }
        return answered.reduce(Duration.zero) { $0 + $1.responseTime } / answered.count
    }

    /// The wrong answers, in order, for the review at the end.
    public var mistakes: [AnswerRecord] { records.filter { !$0.correct } }
}
