import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Curriculum")
struct CurriculumTests {
    static let curriculum = try! Curriculum.builtIn()
    static let situations = StrategySituation.all(in: try! StrategyChart.builtIn(for: .standard))
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let day: TimeInterval = 86_400

    var basicStrategy: Chapter { Self.curriculum.chapter("basic-strategy")! }
    var runningCount: Chapter { Self.curriculum.chapter("running-count")! }

    func chapter(
        _ number: Int,
        drills: [DrillKind] = [.strategyFlashcards],
        milestones: [Milestone] = [],
        exam: Exam? = Exam(drill: .strategyFlashcards, level: 5, questions: 10, passAt: 9, checks: 0),
        available: Bool = true
    ) -> Chapter {
        Chapter(
            id: "chapter-\(number)",
            number: number,
            title: "chapter.\(number).title",
            isAvailable: available,
            drills: drills,
            milestones: milestones,
            exam: exam
        )
    }

    // MARK: - The shipped file

    @Test("The shipped chapters follow D18 E1–E5, D20 D, D21 and D22 E")
    func shippedChapters() throws {
        let chapters = Self.curriculum.chapters
        #expect(
            chapters.map(\.id) == [
                "the-game", "basic-strategy", "running-count", "true-count-and-betting", "deviations", "casino-table",
            ])
        #expect(chapters.allSatisfy { $0.isAvailable })

        let table = chapters[5]
        #expect(table.drills == [.casinoTable])
        #expect(
            table.milestones.map(\.criterion) == [
                .level(.casinoTable, 2), .level(.casinoTable, 3), .level(.casinoTable, 5),
            ])
        #expect(
            table.exam
                == Exam(drill: .casinoTable, level: 4, questions: 20, passAt: 4, checks: 5, passShare: 0.92))

        let deviations = chapters[4]
        #expect(deviations.drills == [.deviations])
        #expect(
            deviations.milestones.map(\.criterion) == [
                .deviationMastery(.keyPlays, share: 0.9), .deviationMastery(.doublesAndTwelves, share: 0.9),
                .deviationMastery(.remaining, share: 0.9), .deviationMastery(.surrender, share: 0.9),
                .level(.deviations, 4),
            ]
        )
        #expect(chapters.allSatisfy { $0.title == "chapter.\($0.id).title" })

        #expect(basicStrategy.drills == [.rulesQuiz, .strategyFlashcards])
        #expect(
            basicStrategy.milestones.map(\.criterion) == [
                .level(.rulesQuiz, 4), .mastery(.hard, share: 0.9), .mastery(.soft, share: 0.9),
                .mastery(.pairs, share: 0.9), .mastery(.surrender, share: 1),
            ]
        )
        #expect(basicStrategy.exam == Exam(drill: .strategyFlashcards, level: 5, questions: 50, passAt: 48, checks: 0))
        // Level 5 is "total hidden, 3 s per decision".
        #expect(StrategyFlashcardsDrill.ladder[4] == .init(showsTotal: false, timeLimit: .seconds(3)))

        #expect(runningCount.drills == [.hiLoValues, .runningCount, .deckCountdown])
        #expect(
            runningCount.milestones.map(\.criterion) == [
                .level(.hiLoValues, 5), .level(.runningCount, 3), .level(.runningCount, 5), .level(.runningCount, 8),
                .level(.deckCountdown, 4),
            ]
        )
        #expect(runningCount.exam == Exam(drill: .deckCountdown, level: 5, questions: 3, passAt: 3, checks: 2))
        // Level 5 is "one card hidden, 30 s".
        #expect(DeckCountdownDrill.ladder[4] == .init(timeLimit: .seconds(30), hidesCard: true))
        #expect(Self.curriculum.chapter("running-count") == runningCount)

        let trueCount = chapters[3]
        #expect(trueCount.drills == [.decksRemaining, .trueCount, .betting, .countToBet])
        #expect(
            trueCount.milestones.map(\.criterion) == [
                .level(.decksRemaining, 3), .level(.trueCount, 2), .level(.trueCount, 5), .level(.betting, 3),
                .level(.countToBet, 3),
            ]
        )
        #expect(trueCount.exam == Exam(drill: .countToBet, level: 3, questions: 32, passAt: 30, checks: 0))
        // Level 3 is "6–10 cards at 0.75 s, 5 s per step"; 32 answers are 8 rounds of 4.
        #expect(
            CountToBetDrill.ladder[2]
                == .init(cardsPerRound: 6...10, pace: .milliseconds(750), stepTimeLimit: .seconds(5)))
        #expect(trueCount.exam!.questions == 8 * CountToBetDrill.Step.allCases.count)
        #expect(Self.curriculum.chapter("missing") == nil)
    }

    @Test("Every milestone and exam of chapters 1 and 2 points to a drill of the chapter and a level of its ladder")
    func milestonesAreReal() {
        for chapter in Self.curriculum.chapters {
            for milestone in chapter.milestones {
                switch milestone.criterion {
                case .level(let drill, let level):
                    #expect(chapter.drills.contains(drill))
                    #expect((1...drill.levelCount).contains(level))
                case .deviationMastery(let group, _):
                    #expect(chapter.drills.contains(.deviations))
                    #expect(Curriculum.standardDeviations.contains { $0.group == group })
                case .mastery(let category, _):
                    #expect(chapter.drills.contains(.strategyFlashcards))
                    #expect(Self.situations.contains { $0.category == category })
                }
            }
            if let exam = chapter.exam {
                #expect(chapter.drills.contains(exam.drill))
                #expect((1...exam.drill.levelCount).contains(exam.level))
            }
        }
    }

    @Test("Ladder sizes per drill")
    func levelCounts() {
        #expect(DrillKind.allCases.map(\.levelCount) == [4, 5, 5, 10, 6, 4, 5, 3, 3, 5, 5])
    }

    @Test("A missing file is reported")
    func missingFile() {
        #expect(throws: Curriculum.LoadError.notFound("missing")) { try Curriculum.load("missing") }
    }

    // MARK: - Validation

    @Test(
        "Unknown drills, milestone kinds and missing fields are rejected",
        arguments: [
            #"{"chapters": [{"id": "a", "number": 1, "title": "t", "available": true, "drills": ["tableDrill"]}]}"#,
            #"{"chapters": [{"id": "a", "number": 1, "title": "t", "available": true, "drills": ["rulesQuiz"], "milestones": [{"id": "m", "title": "t", "kind": "streak"}]}]}"#,
            #"{"chapters": [{"id": "a", "number": 1, "title": "t", "available": true, "drills": ["rulesQuiz"], "exam": {"drill": "rulesQuiz", "level": 1}}]}"#,
            #"{"chapters": [{"id": "a", "number": 1, "available": true}]}"#,
        ]
    )
    func undecodable(json: String) {
        #expect(throws: DecodingError.self) { try Curriculum(jsonData: Data(json.utf8)) }
    }

    @Test("Invalid chapters are rejected")
    func invalid() {
        typealias Failure = Curriculum.ValidationError
        func rejects(_ chapters: [Chapter], _ error: Failure) {
            #expect(throws: error) { try Curriculum(chapters: chapters) }
        }
        rejects([chapter(1), chapter(3)], .chapterOrder)
        rejects([chapter(2)], .chapterOrder)
        var twin = chapter(2)
        twin.id = "chapter-1"
        rejects([chapter(1), twin], .duplicateID("chapter-1"))
        let milestone = Milestone(id: "m", title: "t", criterion: .level(.strategyFlashcards, 2))
        rejects([chapter(1, milestones: [milestone, milestone])], .duplicateID("chapter-1/m"))
        rejects([chapter(1, drills: [], exam: nil)], .noDrills(chapter: "chapter-1"))
        rejects(
            [chapter(1, milestones: [Milestone(id: "m", title: "t", criterion: .level(.runningCount, 2))])],
            .drillNotInChapter(chapter: "chapter-1", .runningCount)
        )
        rejects(
            [
                chapter(
                    1, drills: [.hiLoValues],
                    milestones: [Milestone(id: "m", title: "t", criterion: .mastery(.hard, share: 0.9))], exam: nil)
            ],
            .drillNotInChapter(chapter: "chapter-1", .strategyFlashcards)
        )
        for level in [0, 6] {
            rejects(
                [
                    chapter(
                        1, milestones: [Milestone(id: "m", title: "t", criterion: .level(.strategyFlashcards, level))])
                ],
                .levelOutOfRange(chapter: "chapter-1", .strategyFlashcards, level)
            )
        }
        for share in [0, 1.5] {
            rejects(
                [chapter(1, milestones: [Milestone(id: "m", title: "t", criterion: .mastery(.hard, share: share))])],
                .invalidShare(chapter: "chapter-1", milestone: "m")
            )
        }
        rejects(
            [chapter(1, exam: Exam(drill: .runningCount, level: 1, questions: 10, passAt: 9, checks: 0))],
            .drillNotInChapter(chapter: "chapter-1", .runningCount)
        )
        rejects(
            [chapter(1, exam: Exam(drill: .strategyFlashcards, level: 7, questions: 10, passAt: 9, checks: 0))],
            .levelOutOfRange(chapter: "chapter-1", .strategyFlashcards, 7)
        )
        let impossible = [
            Exam(drill: .strategyFlashcards, level: 5, questions: 10, passAt: 11, checks: 0),
            Exam(drill: .strategyFlashcards, level: 5, questions: 10, passAt: 0, checks: 0),
            Exam(drill: .strategyFlashcards, level: 5, questions: 0, passAt: 0, checks: 0),
            Exam(drill: .strategyFlashcards, level: 5, questions: 10, passAt: 9, checks: 2),
            Exam(drill: .deckCountdown, level: 5, questions: 1, passAt: 1, checks: 2),
        ]
        for exam in impossible {
            rejects(
                [chapter(1, drills: [.strategyFlashcards, .deckCountdown], exam: exam)],
                .impossibleExam(chapter: "chapter-1"))
        }
        #expect(throws: Never.self) { try Curriculum(chapters: []) }
        #expect(throws: Never.self) {
            try Curriculum(chapters: [chapter(1), chapter(2, drills: [], exam: nil, available: false)])
        }
    }

    // MARK: - Progress

    @Test("Milestones: mastery share of a category and the highest level reached")
    func milestones() {
        var progress = LearnerProgress()
        let curriculum = Self.curriculum
        #expect(curriculum.milestoneProgress(of: basicStrategy, progress: progress, situations: Self.situations) == 0)
        for situation in Self.situations where situation.category == .surrender {
            for _ in 0..<3 { progress.mastery.record(situation.id, correct: true, at: start) }
        }
        progress.highestLevels[.rulesQuiz] = 4
        let reached = basicStrategy.milestones.map {
            curriculum.isReached($0, progress: progress, situations: Self.situations)
        }
        #expect(reached == [true, false, false, false, true])
        #expect(curriculum.milestoneProgress(of: basicStrategy, progress: progress, situations: Self.situations) == 0.4)
        progress.highestLevels[.runningCount] = 5
        #expect(
            runningCount.milestones.map { curriculum.isReached($0, progress: progress, situations: Self.situations) }
                == [false, true, true, false, false]
        )
        let empty = curriculum.chapters[3]
        #expect(curriculum.milestoneProgress(of: empty, progress: progress, situations: Self.situations) == 0)
    }

    @Test("Chapter 1 opens with the introduction; a passed exam opens the next chapter")
    func unlocking() {
        let curriculum = Self.curriculum
        var progress = LearnerProgress(passedExams: ["the-game": start])
        func statuses() -> [Curriculum.Status] {
            curriculum.chapters.dropFirst().map {
                curriculum.status(of: $0, progress: progress, records: [], now: start)
            }
        }
        let trueCount = curriculum.chapter("true-count-and-betting")!
        #expect(statuses() == [.open, .locked, .locked, .locked, .locked])
        #expect(curriculum.examToSkip(to: runningCount, progress: progress) == basicStrategy)
        #expect(curriculum.examToSkip(to: basicStrategy, progress: progress) == nil)
        #expect(curriculum.examToSkip(to: trueCount, progress: progress) == nil)
        progress.passedExams["basic-strategy"] = start
        #expect(statuses() == [.passed, .open, .locked, .locked, .locked])
        #expect(curriculum.examToSkip(to: runningCount, progress: progress) == nil)
        #expect(curriculum.examToSkip(to: trueCount, progress: progress) == runningCount)
        progress.passedExams["running-count"] = start
        #expect(statuses() == [.passed, .passed, .open, .locked, .locked])
        #expect(curriculum.isUnlocked(curriculum.chapters[4], progress: progress) == false)
        progress.passedExams["true-count-and-betting"] = start
        #expect(curriculum.isUnlocked(curriculum.chapters[4], progress: progress))
        #expect(curriculum.isUnlocked(curriculum.chapters[5], progress: progress) == false)
        #expect(curriculum.examToSkip(to: curriculum.chapters[5], progress: progress) == curriculum.chapters[4])
        progress.passedExams["deviations"] = start
        #expect(statuses() == [.passed, .passed, .passed, .passed, .open])
    }

    @Test("Skipping needs an open chapter before with an exam")
    func skipping() throws {
        let curriculum = try Curriculum(chapters: [chapter(1, exam: nil), chapter(2), chapter(3)])
        let progress = LearnerProgress()
        #expect(curriculum.examToSkip(to: curriculum.chapters[1], progress: progress) == nil)
        #expect(curriculum.examToSkip(to: curriculum.chapters[2], progress: progress) == nil)
    }

    @Test("A passed chapter needs review after 14 days without practice or below 80 % in its last 50 answers")
    func needsReview() {
        let curriculum = Self.curriculum
        var progress = LearnerProgress()
        #expect(!curriculum.needsReview(basicStrategy, progress: progress, records: [], now: start))
        progress.passedExams["basic-strategy"] = start
        #expect(!curriculum.needsReview(basicStrategy, progress: progress, records: [], now: start + 14 * day - 1))
        #expect(curriculum.needsReview(basicStrategy, progress: progress, records: [], now: start + 14 * day))
        #expect(
            curriculum.status(of: basicStrategy, progress: progress, records: [], now: start + 14 * day) == .needsReview
        )

        func answers(_ right: Int, of count: Int, drill: DrillKind = .strategyFlashcards) -> [AnswerRecord] {
            (0..<count).map { index in
                AnswerRecord(
                    drill: drill,
                    item: "x",
                    correct: index < right,
                    responseTime: .seconds(1),
                    level: 1,
                    date: start + day + Double(index)
                )
            }
        }
        let soon = start + 2 * day
        #expect(!curriculum.needsReview(basicStrategy, progress: progress, records: answers(40, of: 50), now: soon))
        #expect(curriculum.needsReview(basicStrategy, progress: progress, records: answers(39, of: 50), now: soon))
        #expect(!curriculum.needsReview(basicStrategy, progress: progress, records: answers(10, of: 49), now: soon))
        let otherDrills = answers(0, of: 50, drill: .runningCount)
        #expect(!curriculum.needsReview(basicStrategy, progress: progress, records: otherDrills, now: soon))
        // Practice restarts the 14 days.
        let recent = answers(45, of: 50)
        #expect(!curriculum.needsReview(basicStrategy, progress: progress, records: recent, now: start + 14 * day))
        #expect(curriculum.needsReview(basicStrategy, progress: progress, records: recent, now: start + 15 * day + 50))
    }

    @Test("Sessions raise the highest level and fill the mastery book; exams do not count as levels")
    func recordingSessions() throws {
        var progress = LearnerProgress()
        let answer = AnswerRecord(
            drill: .runningCount, item: "running-count", correct: true, responseTime: .seconds(2), level: 4, date: start
        )
        progress.record(
            SessionSummary(
                drill: .runningCount, records: [answer], startLevel: 3, endLevel: 4, adaptiveState: .init(level: 4)))
        #expect(progress.highestLevels == [.runningCount: 4])
        progress.record(
            SessionSummary(
                drill: .runningCount, records: [], startLevel: 2, endLevel: 2, adaptiveState: .init(level: 2)))
        #expect(progress.highestLevels == [.runningCount: 4])
        progress.record(SessionSummary(drill: .runningCount, records: [], startLevel: 8, endLevel: 8))
        #expect(progress.highestLevels == [.runningCount: 4])
        #expect(progress.mastery["running-count"]?.box == 1)

        let decoded = try JSONDecoder().decode(LearnerProgress.self, from: JSONEncoder().encode(progress))
        #expect(decoded == progress)
        let json = String(
            decoding: try JSONEncoder().encode(LearnerProgress(highestLevels: [.hiLoValues: 2])), as: UTF8.self)
        #expect(json.contains(#""highestLevels":{"hiLoValues":2}"#))
    }

    @Test("A passed exam is kept with its first date; a failed one changes nothing")
    func recordingExams() throws {
        var progress = LearnerProgress()
        let failed = ExamResult(
            chapter: "basic-strategy", passed: false, correct: 40, questions: 50, date: start,
            mistakes: ["hard-16-vs-T"])
        progress.record(failed)
        #expect(progress.passedExams.isEmpty)
        progress.record(
            ExamResult(
                chapter: "basic-strategy", passed: true, correct: 49, questions: 50, date: start + day, mistakes: []))
        progress.record(
            ExamResult(
                chapter: "basic-strategy", passed: true, correct: 50, questions: 50, date: start + 2 * day, mistakes: []
            ))
        #expect(progress.passedExams == ["basic-strategy": start + day])
        #expect(try JSONDecoder().decode(ExamResult.self, from: JSONEncoder().encode(failed)) == failed)
    }
}
