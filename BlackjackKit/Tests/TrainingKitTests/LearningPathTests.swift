import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Learning path")
struct LearningPathTests {
    static let curriculum = try! Curriculum.builtIn()
    static let lessons = try! LessonLibrary.builtIn()
    static let situations = StrategySituation.all(in: try! StrategyChart.builtIn(for: .standard))
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    static let introPassed: [String: Date] = ["the-game": Date(timeIntervalSince1970: 1_800_000_000)]

    func next(_ progress: LearnerProgress, needingReview: Set<String> = []) -> NextStep? {
        Self.curriculum.nextStep(
            progress: progress, lessons: Self.lessons, situations: Self.situations, needingReview: needingReview)
    }

    func master(_ category: StrategySituation.Category, in progress: inout LearnerProgress) {
        for situation in Self.situations where situation.category == category {
            for _ in 0..<3 { progress.mastery.record(situation.id, correct: true, at: start) }
        }
    }

    func milestone(_ chapter: Int, _ id: String) -> Milestone {
        Self.curriculum.chapters[chapter].milestones.first { $0.id == id }!
    }

    // MARK: - Continue

    @Test("Continue: the chapter's unseen lessons in reading order come first")
    func lessonsFirst() {
        var progress = LearnerProgress(passedExams: Self.introPassed)
        #expect(next(progress) == .lesson(Self.lessons.lesson("rules-of-the-game")!))
        progress.seenLessons = ["rules-of-the-game", "strategy-chart"]
        #expect(next(progress) == .lesson(Self.lessons.lesson("your-moves")!))
        // Milestones already reached do not skip a lesson.
        progress.highestLevels[.rulesQuiz] = 4
        #expect(next(progress) == .lesson(Self.lessons.lesson("your-moves")!))
    }

    @Test("Continue: then the drill of the first milestone not reached, in the chapter's order")
    func milestoneDrills() {
        var progress = LearnerProgress(
            passedExams: Self.introPassed, seenLessons: ["rules-of-the-game", "your-moves", "strategy-chart"])
        #expect(next(progress) == .drill(.rulesQuiz, milestone: milestone(1, "rules")))
        progress.highestLevels[.rulesQuiz] = 4
        #expect(next(progress) == .drill(.strategyFlashcards, milestone: milestone(1, "hard")))
        master(.hard, in: &progress)
        master(.pairs, in: &progress)
        #expect(next(progress) == .drill(.strategyFlashcards, milestone: milestone(1, "soft")))
        master(.soft, in: &progress)
        #expect(next(progress) == .drill(.strategyFlashcards, milestone: milestone(1, "surrender")))
    }

    @Test("Continue: with every milestone reached, the exam; passing it moves on to chapter 2")
    func examThenNextChapter() {
        var progress = LearnerProgress(
            passedExams: Self.introPassed, seenLessons: ["rules-of-the-game", "your-moves", "strategy-chart"])
        progress.highestLevels[.rulesQuiz] = 4
        for category in StrategySituation.Category.allCases { master(category, in: &progress) }
        let chapter1 = Self.curriculum.chapter("basic-strategy")!
        #expect(next(progress) == .exam(chapter1))

        progress.passedExams[chapter1.id] = start
        #expect(Self.curriculum.currentChapter(progress: progress)?.id == "running-count")
        #expect(next(progress) == .lesson(Self.lessons.lesson("hi-lo-values")!))
        progress.seenLessons.formUnion(["hi-lo-values", "running-count"])
        #expect(next(progress) == .drill(.hiLoValues, milestone: milestone(2, "card-values")))
        progress.highestLevels[.hiLoValues] = 5
        progress.highestLevels[.runningCount] = 8
        #expect(next(progress) == .drill(.deckCountdown, milestone: milestone(2, "countdown")))
        progress.highestLevels[.deckCountdown] = 4
        #expect(next(progress) == .exam(Self.curriculum.chapter("running-count")!))
    }

    @Test("Continue: a test-out pass skips the chapter, whatever was practised")
    func testOut() {
        let progress = LearnerProgress(passedExams: ["basic-strategy": start])
        #expect(next(progress) == .lesson(Self.lessons.lesson("hi-lo-values")!))
    }

    @Test("Continue: with every available chapter passed, a chapter that needs review, or nothing")
    func allPassed() {
        let progress = LearnerProgress(passedExams: [
            "basic-strategy": start, "running-count": start, "true-count-and-betting": start, "deviations": start,
            "casino-table": start,
        ])
        #expect(Self.curriculum.currentChapter(progress: progress) == nil)
        #expect(next(progress) == nil)
        #expect(
            next(progress, needingReview: ["running-count"])
                == .review(Self.curriculum.chapter("running-count")!, .deckCountdown))
        #expect(
            next(progress, needingReview: ["running-count", "basic-strategy"])
                == .review(Self.curriculum.chapter("basic-strategy")!, .strategyFlashcards))
    }

    // MARK: - Streak

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        calendar.firstWeekday = 2
        return calendar
    }

    /// Noon on a day of December 2026 in Warsaw.
    func december(_ day: Int, hour: Int = 12) -> Date {
        Self.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    @Test("Streak: days in a row up to today, or up to yesterday until today ends")
    func streak() {
        let calendar = Self.calendar
        let today = december(10)
        #expect(PracticeStreak(days: [], today: today, calendar: calendar).length == 0)

        let withToday = PracticeStreak(
            days: [december(10, hour: 8), december(9), december(8), december(6)], today: today, calendar: calendar)
        #expect(withToday.length == 3)
        #expect(withToday.practisedToday)

        let untilYesterday = PracticeStreak(days: [december(9), december(8)], today: today, calendar: calendar)
        #expect(untilYesterday.length == 2)
        #expect(!untilYesterday.practisedToday)

        let broken = PracticeStreak(days: [december(8), december(7)], today: today, calendar: calendar)
        #expect(broken.length == 0)

        // Several sessions on one day count once; late at night is still that day.
        let sameDay = PracticeStreak(
            days: [december(10, hour: 1), december(10, hour: 23), december(9, hour: 23)], today: today,
            calendar: calendar)
        #expect(sameDay.length == 2)
    }

    @Test("Streak: counts across a daylight saving change")
    func streakAcrossDST() {
        let calendar = Self.calendar
        // Clocks went back in Warsaw on 25 October 2026.
        let days = (20...28).map { calendar.date(from: DateComponents(year: 2026, month: 10, day: $0, hour: 9))! }
        let today = calendar.date(from: DateComponents(year: 2026, month: 10, day: 28, hour: 20))!
        #expect(PracticeStreak(days: days, today: today, calendar: calendar).length == 9)
    }

    @Test("Week strip: the calendar week holding today, with practised, today and future days")
    func week() {
        let calendar = Self.calendar
        // 10 December 2026 is a Thursday; the week starts on Monday the 7th.
        let streak = PracticeStreak(
            days: [december(7), december(9), december(10), december(3)], today: december(10), calendar: calendar)
        #expect(streak.week.map(\.date) == (7...13).map { calendar.startOfDay(for: december($0)) })
        #expect(streak.week.map(\.practised) == [true, false, true, true, false, false, false])
        #expect(streak.week.map(\.isToday) == [false, false, false, true, false, false, false])
        #expect(streak.week.map(\.isFuture) == [false, false, false, false, true, true, true])

        var sunday = calendar
        sunday.firstWeekday = 1
        let fromSunday = PracticeStreak(days: [], today: december(10), calendar: sunday)
        #expect(fromSunday.week.first?.date == sunday.startOfDay(for: december(6)))
    }

    // MARK: - Exam review

    @Test("Exam review: strategy mistakes grouped by category in chart order, with practice of those categories")
    func strategyReview() {
        let result = ExamResult(
            chapter: "basic-strategy", passed: false, correct: 46, questions: 50, date: start,
            mistakes: ["pair-8-vs-A", "soft-18-vs-9", "pair-9-vs-7", "unknown-item"])
        let review = ExamReview(result: result, situations: Self.situations)
        let byID = Dictionary(uniqueKeysWithValues: Self.situations.map { ($0.id, $0) })
        #expect(
            review.areas == [
                .strategy(.soft, missed: [byID["soft-18-vs-9"]!]),
                .strategy(.pairs, missed: [byID["pair-8-vs-A"]!, byID["pair-9-vs-7"]!]),
            ])
        #expect(review.practice == PracticeSetup(drill: .strategyFlashcards, categories: [.soft, .pairs]))
    }

    @Test("Exam review: deck countdown checks, final count and hidden card")
    func countingReview() {
        func review(_ mistakes: [String]) -> ExamReview {
            ExamReview(
                result: ExamResult(
                    chapter: "running-count", passed: mistakes.isEmpty, correct: 3 - mistakes.count, questions: 3,
                    date: start, mistakes: mistakes),
                situations: Self.situations)
        }
        let checks = review([DeckCountdownDrill.checkItem, DeckCountdownDrill.checkItem])
        #expect(checks.areas == [.countChecks(missed: 2)])
        #expect(checks.practice == PracticeSetup(drill: .runningCount))

        let end = review([DeckCountdownDrill.checkItem, DeckCountdownDrill.hiddenCardItem])
        #expect(end.areas == [.countChecks(missed: 1), .hiddenCard])
        #expect(end.practice == PracticeSetup(drill: .deckCountdown))
        #expect(review([DeckCountdownDrill.countItem]).areas == [.finalCount])

        let passed = review([])
        #expect(passed.areas.isEmpty)
        #expect(passed.practice == nil)
    }
}
