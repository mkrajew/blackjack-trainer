import BlackjackCore
import Foundation

/// What the user has achieved, as plain values the app stores: mastery, the highest level reached in each drill
/// and the chapters whose exam was passed.
public struct LearnerProgress: Hashable, Sendable, Codable {
    public var mastery: MasteryBook
    /// The highest adaptive level reached per drill. Exams, which run at a fixed level, do not count.
    public var highestLevels: [DrillKind: Int]
    /// Chapter ids of passed exams, with the date of the first pass.
    public var passedExams: [String: Date]
    /// Ids of the lessons the user has read to the end.
    public var seenLessons: Set<String>

    public init(
        mastery: MasteryBook = MasteryBook(),
        highestLevels: [DrillKind: Int] = [:],
        passedExams: [String: Date] = [:],
        seenLessons: Set<String> = []
    ) {
        self.mastery = mastery
        self.highestLevels = highestLevels
        self.passedExams = passedExams
        self.seenLessons = seenLessons
    }

    /// Progress stored by an earlier version has no `seenLessons`.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        mastery = try container.decode(MasteryBook.self, forKey: .mastery)
        highestLevels = try container.decode([DrillKind: Int].self, forKey: .highestLevels)
        passedExams = try container.decode([String: Date].self, forKey: .passedExams)
        seenLessons = try container.decodeIfPresent(Set<String>.self, forKey: .seenLessons) ?? []
    }

    /// Adds a finished session: its answers go into the mastery book and, for an adaptive session, its levels
    /// count towards the highest level.
    public mutating func record(_ summary: SessionSummary) {
        mastery.record(summary.records)
        guard summary.adaptiveState != nil else { return }
        let levels = [summary.startLevel, summary.endLevel] + summary.records.map(\.level)
        highestLevels[summary.drill] = max(highestLevels[summary.drill, default: 0], levels.max()!)
    }

    /// Adds an exam result; a pass is kept with its first date.
    public mutating func record(_ result: ExamResult) {
        guard result.passed, passedExams[result.chapter] == nil else { return }
        passedExams[result.chapter] = result.date
    }
}

/// The outcome of an exam: passed or not yet, with what to improve.
public struct ExamResult: Hashable, Sendable, Codable {
    public var chapter: String
    public var passed: Bool
    public var correct: Int
    public var questions: Int
    public var date: Date
    /// Items answered wrong or not in time, in order; questions never reached are not listed.
    public var mistakes: [String]

    public init(chapter: String, passed: Bool, correct: Int, questions: Int, date: Date, mistakes: [String]) {
        self.chapter = chapter
        self.passed = passed
        self.correct = correct
        self.questions = questions
        self.date = date
        self.mistakes = mistakes
    }
}

extension Exam {
    /// A session for the exam: the drill at the exam's level, a fixed number of questions, no adaptation and no
    /// feedback.
    public func session<D: Drill>(_ drill: D, clock: TrainingClock = .live) -> TrainingSession<D> {
        var drill = drill
        drill.level = level
        return TrainingSession(drill: drill, questionLimit: questions, revealsAnswers: false, clock: clock)
    }

    /// The chapter 1 exam's drill: situations from every category at random, whatever the mastery (D18 E2).
    public func strategyFlashcards(advisor: StrategyAdvisor, date: Date, seed: UInt64) -> StrategyFlashcardsDrill {
        StrategyFlashcardsDrill(
            advisor: advisor,
            selection: .random(Set(StrategySituation.Category.allCases)),
            level: level,
            date: date,
            seed: seed
        )
    }

    /// The chapter 4 exam's drill: every deviation situation at most once, at random, whatever the mastery (D21).
    public func deviations(advisor: StrategyAdvisor, date: Date, seed: UInt64) -> DeviationsDrill {
        DeviationsDrill(advisor: advisor, selection: .random, level: level, date: date, seed: seed)
    }

    /// The chapter 2 exam's drill: one deck at the exam's level with its checks (D18 E4).
    public func deckCountdown(system: CountingSystem = .hiLo, seed: UInt64) -> DeckCountdownDrill {
        DeckCountdownDrill(system: system, level: level, checks: checks, seed: seed)
    }

    /// The chapter 3 exam's drill: rounds of count to bet at the exam's level (D20 D2).
    public func countToBet(
        rules: RuleSet = .standard,
        system: CountingSystem = .hiLo,
        ramp: BetRamp = .standard,
        seed: UInt64
    ) -> CountToBetDrill {
        CountToBetDrill(rules: rules, system: system, ramp: ramp, level: level, seed: seed)
    }

    /// Passed with at least ``passAt`` right answers; unanswered questions count as wrong.
    public func grade(_ summary: SessionSummary, chapter: String, date: Date) -> ExamResult {
        ExamResult(
            chapter: chapter,
            passed: summary.correctCount >= passAt,
            correct: summary.correctCount,
            questions: questions,
            date: date,
            mistakes: summary.mistakes.map(\.item)
        )
    }
}
