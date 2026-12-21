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
    /// Ids of the introduction's guided rounds the user has played to the end.
    public var completedScenarios: Set<String>

    public init(
        mastery: MasteryBook = MasteryBook(),
        highestLevels: [DrillKind: Int] = [:],
        passedExams: [String: Date] = [:],
        seenLessons: Set<String> = [],
        completedScenarios: Set<String> = []
    ) {
        self.mastery = mastery
        self.highestLevels = highestLevels
        self.passedExams = passedExams
        self.seenLessons = seenLessons
        self.completedScenarios = completedScenarios
    }

    /// Progress stored by an earlier version has no `seenLessons` or `completedScenarios`.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        mastery = try container.decode(MasteryBook.self, forKey: .mastery)
        highestLevels = try container.decode([DrillKind: Int].self, forKey: .highestLevels)
        passedExams = try container.decode([String: Date].self, forKey: .passedExams)
        seenLessons = try container.decodeIfPresent(Set<String>.self, forKey: .seenLessons) ?? []
        completedScenarios = try container.decodeIfPresent(Set<String>.self, forKey: .completedScenarios) ?? []
    }

    /// Adds a finished session: its answers go into the mastery book and, for an adaptive session, its levels
    /// count towards the highest level.
    public mutating func record(_ summary: SessionSummary) {
        mastery.record(summary.records)
        guard summary.adaptiveState != nil else { return }
        let levels = [summary.startLevel, summary.endLevel] + summary.records.map(\.level)
        highestLevels[summary.drill] = max(highestLevels[summary.drill, default: 0], levels.max()!)
    }

    /// Marks a guided round as played; with every round of its chapter played, the chapter is passed (D23).
    public mutating func complete(_ scenario: IntroScenario, in library: IntroLibrary, at date: Date) {
        completedScenarios.insert(scenario.id)
        let all = library.scenarios(inChapter: scenario.chapter)
        if all.allSatisfy({ completedScenarios.contains($0.id) }), passedExams[scenario.chapter] == nil {
            passedExams[scenario.chapter] = date
        }
    }

    /// Passes the introduction without playing it, for a player who knows the game.
    public mutating func skipIntroduction(_ chapter: String, at date: Date) {
        if passedExams[chapter] == nil { passedExams[chapter] = date }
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
        // The table ends after its rounds, whatever the number of answers.
        let limit = drill.kind == .casinoTable ? nil : questions
        return TrainingSession(drill: drill, questionLimit: limit, revealsAnswers: false, clock: clock)
    }

    /// The chapter 5 exam's drill: the exam's rounds at its level with its count checks spread over them (D22 E3).
    public func casinoTable(
        rules: RuleSet = .standard,
        system: CountingSystem = .hiLo,
        advisor: StrategyAdvisor,
        ramp: BetRamp = .standard,
        seed: UInt64
    ) -> CasinoTableDrill {
        CasinoTableDrill(
            rules: rules, system: system, advisor: advisor, ramp: ramp, level: level, rounds: questions,
            checks: checks, isExam: true, seed: seed)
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

    /// Passed with at least ``passAt`` right answers; unanswered questions count as wrong. At the table, passed
    /// with at least ``passAt`` right count checks and at least ``passShare`` of the other answers right, over all
    /// the rounds played (D22 E3).
    public func grade(_ summary: SessionSummary, chapter: String, date: Date) -> ExamResult {
        var passed = summary.correctCount >= passAt
        var asked = questions
        if let passShare {
            let isCheck = { (record: AnswerRecord) in CasinoTableDrill.Kind(item: record.item)?.isCountCheck == true }
            let checks = summary.records.filter(isCheck)
            let others = summary.records.filter { !isCheck($0) }
            // Division, not multiplication: 46 / 50 rounds to the same double as the literal 0.92.
            let share = others.isEmpty ? 0 : Double(others.count { $0.correct }) / Double(others.count)
            passed = !summary.endedEarly && checks.count { $0.correct } >= passAt && share >= passShare
            asked = summary.records.count
        }
        return ExamResult(
            chapter: chapter,
            passed: passed,
            correct: summary.correctCount,
            questions: asked,
            date: date,
            mistakes: summary.mistakes.map(\.item)
        )
    }
}
