import BlackjackCore
import Foundation
import TrainingKit

/// Something the Learn map or Continue opens as a full-screen cover: a lesson, a guided round of the introduction, a
/// practice session or an exam.
enum LearnDestination: Identifiable, Hashable {
    case lesson(Lesson)
    case intro(IntroScenario)
    case practice(PracticeSetup)
    case exam(Chapter)

    var id: Self { self }
}

/// The learning path as the Learn map and Continue show it, worked out by TrainingKit from the user's training
/// record: each chapter's status, the streak and what comes next.
struct LearningPath {
    let curriculum: Curriculum
    let lessons: LessonLibrary
    let scenarios: IntroLibrary
    let progress: LearnerProgress
    let situations: [StrategySituation]
    let deviations: [DeviationSituation]
    let statuses: [String: Curriculum.Status]
    let streak: PracticeStreak
    let next: NextStep?

    /// Reads what the path needs from the store; `nil` when the shipped chapters or lessons cannot be loaded.
    /// - Parameter unlocksAllChapters: The developer setting: a locked chapter shows as open, so its lessons and
    ///   exam can be tried. The training record and Continue are not changed.
    @MainActor
    init?(
        training: TrainingStore,
        rules: RuleSet,
        unlocksAllChapters: Bool = false,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        guard let curriculum = Self.curriculum, let lessons = Self.lessons, let scenarios = Self.scenarios else {
            return nil
        }
        let progress = training.progress
        let situations = (try? StrategyChart.builtIn(for: rules)).map(StrategySituation.all(in:)) ?? []
        var statuses: [String: Curriculum.Status] = [:]
        for chapter in curriculum.chapters {
            let records =
                (try? training.answers(for: Set(chapter.drills), limit: Curriculum.reviewWindow)) ?? []
            let status = curriculum.status(of: chapter, progress: progress, records: records, now: now)
            statuses[chapter.id] = unlocksAllChapters && status == .locked ? .open : status
        }
        self.init(
            curriculum: curriculum,
            lessons: lessons,
            scenarios: scenarios,
            progress: progress,
            situations: situations,
            deviations: DeviationSituation.builtIn(rules: rules),
            statuses: statuses,
            streak: PracticeStreak(
                days: (try? training.practiceDays(calendar: calendar)) ?? [], today: now, calendar: calendar)
        )
    }

    init(
        curriculum: Curriculum,
        lessons: LessonLibrary,
        scenarios: IntroLibrary = .empty,
        progress: LearnerProgress,
        situations: [StrategySituation],
        deviations: [DeviationSituation] = Curriculum.standardDeviations,
        statuses: [String: Curriculum.Status],
        streak: PracticeStreak
    ) {
        self.curriculum = curriculum
        self.lessons = lessons
        self.scenarios = scenarios
        self.progress = progress
        self.situations = situations
        self.deviations = deviations
        self.statuses = statuses
        self.streak = streak
        next = curriculum.nextStep(
            progress: progress,
            lessons: lessons,
            scenarios: scenarios,
            situations: situations,
            deviations: deviations,
            needingReview: Set(statuses.filter { $0.value == .needsReview }.keys)
        )
    }

    private static let curriculum = try? Curriculum.builtIn()
    private static let lessons = try? LessonLibrary.builtIn()
    private static let scenarios = try? IntroLibrary.builtIn()

    func status(of chapter: Chapter) -> Curriculum.Status {
        statuses[chapter.id] ?? .locked
    }

    /// The chapter the user works on, shown expanded.
    var currentChapter: Chapter? {
        curriculum.currentChapter(progress: progress)
    }

    func isReached(_ milestone: Milestone) -> Bool {
        curriculum.isReached(milestone, progress: progress, situations: situations, deviations: deviations)
    }

    func share(of milestone: Milestone) -> Double {
        curriculum.share(of: milestone, progress: progress, situations: situations, deviations: deviations)
    }

    /// Guided rounds of the introduction the user has played.
    func playedRounds(of chapter: Chapter) -> Int {
        scenarios.scenarios(inChapter: chapter.id).count { progress.completedScenarios.contains($0.id) }
    }

    func milestoneProgress(of chapter: Chapter) -> Double {
        curriculum.milestoneProgress(of: chapter, progress: progress, situations: situations, deviations: deviations)
    }

    /// What the next step opens.
    static func destination(of step: NextStep) -> LearnDestination {
        switch step {
        case .lesson(let lesson): .lesson(lesson)
        case .scenario(let scenario): .intro(scenario)
        case .drill(let drill, _): .practice(PracticeSetup(drill: drill))
        case .exam(let chapter): .exam(chapter)
        case .review(_, let drill): .practice(PracticeSetup(drill: drill))
        }
    }
}

extension NextStep {
    /// Where Continue resumes, in words: "Lesson: Your moves", "Strategy flashcards · Hard hands".
    var detail: String {
        switch self {
        case .lesson(let lesson):
            String(
                localized: "Lesson: \(lesson.localizedTitle)",
                comment: "Continue: the next step is a lesson, e.g. 'Lesson: Your moves'")
        case .scenario(let scenario):
            String(
                localized: "Play: \(scenario.localizedTitle)",
                comment: "Continue: the next step is a guided round of the introduction, e.g. 'Play: Blackjack'")
        case .drill(let drill, let milestone):
            String(
                localized: "\(drill.title) · \(milestone.localizedTitle)",
                comment:
                    "Continue: the drill and the milestone it works towards, e.g. 'Strategy flashcards · Hard hands'")
        case .exam(let chapter):
            String(
                localized: "Chapter \(chapter.number) exam",
                comment: "Continue: the next step is the chapter exam, e.g. 'Chapter 1 exam'")
        case .review(let chapter, let drill):
            String(
                localized: "Review \(chapter.localizedTitle) · \(drill.title)",
                comment: "Continue: review a passed chapter, e.g. 'Review Basic strategy · Strategy flashcards'")
        }
    }
}

extension Lesson {
    /// The lesson's title from the String Catalog (the JSON holds the key).
    var localizedTitle: String {
        String(localized: String.LocalizationValue(title))
    }
}

extension LearningPath {
    /// A path for previews from sample progress, with standard rules.
    static func preview(_ progress: LearnerProgress, needingReview: Set<String> = [], practiceDays: [Date]? = nil)
        -> LearningPath
    {
        let curriculum = try! Curriculum.builtIn()
        let now = Date.now
        var statuses: [String: Curriculum.Status] = [:]
        for chapter in curriculum.chapters {
            let status = curriculum.status(of: chapter, progress: progress, records: [], now: now)
            statuses[chapter.id] = needingReview.contains(chapter.id) && status == .passed ? .needsReview : status
        }
        let days = practiceDays ?? [0, 1, 2, 4].map { now.addingTimeInterval(-Double($0) * 86_400) }
        return LearningPath(
            curriculum: curriculum,
            lessons: try! LessonLibrary.builtIn(),
            scenarios: try! IntroLibrary.builtIn(),
            progress: progress,
            situations: StrategySituation.all(in: try! StrategyChart.builtIn(for: .standard)),
            statuses: statuses,
            streak: PracticeStreak(days: days, today: now, calendar: .current)
        )
    }
}

extension LearnerProgress {
    /// The introduction half played.
    static var previewIntro: LearnerProgress {
        LearnerProgress(completedScenarios: ["first-hand", "hit", "bust", "soft-hand"])
    }

    /// Chapter 1 in progress: the introduction passed, lessons read, rules and hard hands reached.
    static var previewChapter1: LearnerProgress {
        var progress = LearnerProgress(
            highestLevels: [.rulesQuiz: 4, .strategyFlashcards: 3],
            passedExams: ["the-game": .now.addingTimeInterval(-9 * 86_400)],
            seenLessons: ["rules-of-the-game", "your-moves", "strategy-chart"]
        )
        let chart = try! StrategyChart.builtIn(for: .standard)
        for situation in StrategySituation.all(in: chart) where situation.category == .hard {
            for _ in 0..<3 { progress.mastery.record(situation.id, correct: true, at: .now) }
        }
        return progress
    }

    /// Chapter 1 passed, chapter 2 started.
    static var previewChapter2: LearnerProgress {
        var progress = previewChapter1
        progress.passedExams["basic-strategy"] = .now.addingTimeInterval(-3 * 86_400)
        progress.seenLessons.insert("hi-lo-values")
        progress.highestLevels[.hiLoValues] = 5
        progress.highestLevels[.runningCount] = 4
        return progress
    }
}
