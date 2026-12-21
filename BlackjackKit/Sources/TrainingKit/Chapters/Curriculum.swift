import BlackjackCore
import Foundation

/// The chapters (the introduction and the five of the path), validated on load, and what the user's results mean for them: milestones, unlocking,
/// test-out and "needs review" (D18 E1–E8).
public struct Curriculum: Hashable, Sendable {
    public enum ValidationError: Error, Hashable, Sendable {
        /// Chapters must be numbered in file order, from 0 (an introduction first) or from 1.
        case chapterOrder
        case duplicateID(String)
        /// An available chapter without drills.
        case noDrills(chapter: String)
        /// A milestone or exam uses a drill the chapter does not have.
        case drillNotInChapter(chapter: String, DrillKind)
        case levelOutOfRange(chapter: String, DrillKind, Int)
        case invalidShare(chapter: String, milestone: String)
        /// Questions, pass mark and checks that cannot work together.
        case impossibleExam(chapter: String)
    }

    public enum LoadError: Error, Hashable, Sendable {
        case notFound(String)
    }

    /// Where a chapter stands for the user.
    public enum Status: String, Hashable, Sendable {
        /// Shown, but its drills come in a later version.
        case comingLater
        /// The chapter before it is not passed yet.
        case locked
        /// Unlocked and not passed: practice, or take the exam (test-out).
        case open
        case passed
        /// Passed, but not practised for a while or practised badly lately.
        case needsReview
    }

    /// A passed chapter needs review after this long without practice…
    public static let reviewAfter: TimeInterval = 14 * 86_400
    /// …or when the share of right answers among its last ``reviewWindow`` answers is below ``reviewAccuracy``.
    public static let reviewWindow = 50
    public static let reviewAccuracy = 0.8

    /// The deviation situations of the standard table.
    public static let standardDeviations = DeviationSituation.builtIn(rules: .standard)

    public let chapters: [Chapter]

    public init(chapters: [Chapter]) throws(ValidationError) {
        try Self.validate(chapters)
        self.chapters = chapters
    }

    /// Decodes and validates chapters from JSON: `{ "chapters": [ … ] }`.
    public init(jsonData: Data) throws {
        struct File: Decodable { var chapters: [Chapter] }
        let file = try JSONDecoder().decode(File.self, from: jsonData)
        try self.init(chapters: file.chapters)
    }

    /// The chapters shipped in the package.
    public static func builtIn() throws -> Curriculum {
        try load("chapters")
    }

    static func load(_ name: String) throws -> Curriculum {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Chapters") else {
            throw LoadError.notFound(name)
        }
        return try Curriculum(jsonData: Data(contentsOf: url))
    }

    public func chapter(_ id: String) -> Chapter? {
        chapters.first { $0.id == id }
    }

    /// Whether the chapter is done: its exam is passed. The introduction is also done once any later chapter's exam
    /// is passed, so a player who tested out of the basics, or started before it existed, is never sent back (D23).
    public func isPassed(_ chapter: Chapter, progress: LearnerProgress) -> Bool {
        if progress.passedExams[chapter.id] != nil { return true }
        guard chapter.isIntroduction, let index = chapters.firstIndex(where: { $0.id == chapter.id }) else {
            return false
        }
        return chapters[(index + 1)...].contains { progress.passedExams[$0.id] != nil }
    }

    // MARK: - Progress

    /// Whether the user has reached a milestone. `situations` and `deviations` are the strategy and deviation
    /// situations of the user's rules.
    public func isReached(
        _ milestone: Milestone,
        progress: LearnerProgress,
        situations: [StrategySituation],
        deviations: [DeviationSituation] = Curriculum.standardDeviations
    ) -> Bool {
        switch milestone.criterion {
        case .deviationMastery(let group, let share):
            let ids = deviations.filter { $0.group == group }.map(\.id)
            return ids.isEmpty || progress.mastery.masteredShare(of: ids) >= share
        case .mastery(let category, let share):
            let ids = situations.filter { $0.category == category }.map(\.id)
            return progress.mastery.masteredShare(of: ids) >= share
        case .level(let drill, let level):
            return progress.highestLevels[drill, default: 0] >= level
        }
    }

    /// Share of the chapter's milestones reached, from 0 to 1; 0 for a chapter without milestones.
    public func milestoneProgress(
        of chapter: Chapter,
        progress: LearnerProgress,
        situations: [StrategySituation],
        deviations: [DeviationSituation] = Curriculum.standardDeviations
    ) -> Double {
        guard !chapter.milestones.isEmpty else { return 0 }
        let reached = chapter.milestones.count {
            isReached($0, progress: progress, situations: situations, deviations: deviations)
        }
        return Double(reached) / Double(chapter.milestones.count)
    }

    /// The first chapter is open from the start; passing a chapter's exam opens the next one (D18 E6).
    public func isUnlocked(_ chapter: Chapter, progress: LearnerProgress) -> Bool {
        guard let index = chapters.firstIndex(where: { $0.id == chapter.id }) else { return false }
        return index == 0 || isPassed(chapters[index - 1], progress: progress)
    }

    public func status(
        of chapter: Chapter,
        progress: LearnerProgress,
        records: [AnswerRecord],
        now: Date
    ) -> Status {
        guard chapter.isAvailable else { return .comingLater }
        guard isUnlocked(chapter, progress: progress) else { return .locked }
        guard isPassed(chapter, progress: progress) else { return .open }
        return needsReview(chapter, progress: progress, records: records, now: now) ? .needsReview : .passed
    }

    /// The exam behind "Take the test to skip" on a locked chapter: the exam of the open chapter before it, if
    /// that chapter has one (D18 E6).
    public func examToSkip(to chapter: Chapter, progress: LearnerProgress) -> Chapter? {
        guard chapter.isAvailable, !isUnlocked(chapter, progress: progress),
            let index = chapters.firstIndex(where: { $0.id == chapter.id })
        else { return nil }
        let previous = chapters[index - 1]
        guard isUnlocked(previous, progress: progress), previous.exam != nil else { return nil }
        return previous
    }

    /// A passed chapter needs review after ``reviewAfter`` without practice (counted from the exam when there is no
    /// practice since), or when fewer than ``reviewAccuracy`` of its last ``reviewWindow`` answers were right
    /// (D18 E7). `records` may hold every drill's answers; only the chapter's drills count.
    public func needsReview(_ chapter: Chapter, progress: LearnerProgress, records: [AnswerRecord], now: Date) -> Bool {
        guard !chapter.isIntroduction, let passed = progress.passedExams[chapter.id] else { return false }
        let own = records.filter { chapter.drills.contains($0.drill) }.sorted { $0.date < $1.date }
        let lastPractice = max(passed, own.last?.date ?? passed)
        if now.timeIntervalSince(lastPractice) >= Self.reviewAfter { return true }
        let recent = own.suffix(Self.reviewWindow)
        guard recent.count == Self.reviewWindow else { return false }
        return Double(recent.count { $0.correct }) / Double(Self.reviewWindow) < Self.reviewAccuracy
    }

    // MARK: - Validation

    private static func validate(_ chapters: [Chapter]) throws(ValidationError) {
        let first = chapters.first?.number ?? 1
        guard first == 0 || first == 1, chapters.enumerated().allSatisfy({ $0.offset + first == $0.element.number })
        else { throw .chapterOrder }
        guard chapters.dropFirst().allSatisfy({ !$0.isIntroduction }) else { throw .chapterOrder }
        var ids: Set<String> = []
        for chapter in chapters {
            guard ids.insert(chapter.id).inserted else { throw .duplicateID(chapter.id) }
            guard !chapter.isAvailable || chapter.isIntroduction || !chapter.drills.isEmpty else {
                throw .noDrills(chapter: chapter.id)
            }
            var milestoneIDs: Set<String> = []
            for milestone in chapter.milestones {
                guard milestoneIDs.insert(milestone.id).inserted else {
                    throw .duplicateID("\(chapter.id)/\(milestone.id)")
                }
                switch milestone.criterion {
                case .mastery(_, let share):
                    try requireDrill(.strategyFlashcards, in: chapter)
                    guard share > 0 && share <= 1 else {
                        throw .invalidShare(chapter: chapter.id, milestone: milestone.id)
                    }
                case .deviationMastery(_, let share):
                    try requireDrill(.deviations, in: chapter)
                    guard share > 0 && share <= 1 else {
                        throw .invalidShare(chapter: chapter.id, milestone: milestone.id)
                    }
                case .level(let drill, let level):
                    try requireLevel(level, of: drill, in: chapter)
                }
            }
            if chapter.isIntroduction && (chapter.exam != nil || !chapter.milestones.isEmpty) {
                throw .impossibleExam(chapter: chapter.id)
            }
            if let exam = chapter.exam {
                try requireLevel(exam.level, of: exam.drill, in: chapter)
                let fits: Bool
                switch exam.drill {
                case .casinoTable:
                    fits =
                        exam.questions >= 2 && (1...exam.questions - 1).contains(exam.checks)
                        && (1...exam.checks).contains(exam.passAt)
                        && exam.passShare.map { $0 > 0 && $0 <= 1 } == true
                case .deckCountdown:
                    fits =
                        exam.questions >= 1 && (1...exam.questions).contains(exam.passAt)
                        && exam.questions == exam.checks + 1 && exam.passShare == nil
                default:
                    fits =
                        exam.questions >= 1 && (1...exam.questions).contains(exam.passAt) && exam.checks == 0
                        && exam.passShare == nil
                }
                guard fits else { throw .impossibleExam(chapter: chapter.id) }
            }
        }
    }

    private static func requireDrill(_ drill: DrillKind, in chapter: Chapter) throws(ValidationError) {
        guard chapter.drills.contains(drill) else { throw .drillNotInChapter(chapter: chapter.id, drill) }
    }

    private static func requireLevel(_ level: Int, of drill: DrillKind, in chapter: Chapter) throws(ValidationError) {
        try requireDrill(drill, in: chapter)
        guard (1...drill.levelCount).contains(level) else {
            throw .levelOutOfRange(chapter: chapter.id, drill, level)
        }
    }
}
