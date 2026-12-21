import Foundation

/// What Continue starts: the next thing to do on the learning path.
public enum NextStep: Hashable, Sendable {
    /// A lesson of the current chapter the user has not read to the end.
    case lesson(Lesson)
    /// A guided round of the introduction the user has not played yet.
    case scenario(IntroScenario)
    /// The drill that works towards the first milestone of the current chapter not reached yet.
    case drill(DrillKind, milestone: Milestone)
    /// Every milestone of the current chapter is reached: its exam.
    case exam(Chapter)
    /// Every available chapter is passed, but one needs review: practise its drill.
    case review(Chapter, DrillKind)
}

extension Curriculum {
    /// The chapter the user works on: the first available chapter that is unlocked and not passed, or `nil` when
    /// every available chapter is passed.
    public func currentChapter(progress: LearnerProgress) -> Chapter? {
        chapters.first { $0.isAvailable && isUnlocked($0, progress: progress) && !isPassed($0, progress: progress) }
    }

    /// The drill that trains a milestone: its drill for a level, strategy flashcards for strategy mastery, the
    /// deviations drill for deviation mastery.
    public static func drill(for milestone: Milestone) -> DrillKind {
        switch milestone.criterion {
        case .mastery: .strategyFlashcards
        case .deviationMastery: .deviations
        case .level(let drill, _): drill
        }
    }

    /// What Continue starts: in the current chapter an unseen lesson, then the drill of the first milestone not
    /// reached, then the exam. With every available chapter passed, the first chapter in `needingReview` (chapter
    /// ids) gets a review session of its exam's drill; otherwise there is nothing next.
    public func nextStep(
        progress: LearnerProgress,
        lessons: LessonLibrary,
        scenarios: IntroLibrary = .empty,
        situations: [StrategySituation],
        deviations: [DeviationSituation] = Curriculum.standardDeviations,
        needingReview: Set<String> = []
    ) -> NextStep? {
        guard let chapter = currentChapter(progress: progress) else {
            guard let review = chapters.first(where: { needingReview.contains($0.id) }),
                let drill = review.exam?.drill ?? review.drills.first
            else { return nil }
            return .review(review, drill)
        }
        if chapter.isIntroduction {
            return scenarios.scenarios(inChapter: chapter.id)
                .first { !progress.completedScenarios.contains($0.id) }.map(NextStep.scenario)
        }
        if let lesson = lessons.lessons(inChapter: chapter.id).first(where: { !progress.seenLessons.contains($0.id) }) {
            return .lesson(lesson)
        }
        if let milestone = chapter.milestones.first(where: {
            !isReached($0, progress: progress, situations: situations, deviations: deviations)
        }) {
            return .drill(Self.drill(for: milestone), milestone: milestone)
        }
        if chapter.exam != nil { return .exam(chapter) }
        return nil
    }
}

/// The day streak and the week strip on the Learn map, from the days with at least one finished session.
public struct PracticeStreak: Hashable, Sendable {
    /// One cell of the week strip.
    public struct Day: Hashable, Sendable, Identifiable {
        /// The start of the day.
        public var date: Date
        public var practised: Bool
        public var isToday: Bool
        /// After today: nothing to show yet.
        public var isFuture: Bool

        public var id: Date { date }
    }

    /// Days in a row with practice, up to today. A streak that reached yesterday still counts until today ends,
    /// so it does not drop to 0 in the morning.
    public let length: Int
    public let practisedToday: Bool
    /// The seven days of the calendar week holding today, in the calendar's order.
    public let week: [Day]

    /// - Parameter days: Any dates on the days the user practised; only their day in `calendar` counts.
    public init(days: [Date], today: Date, calendar: Calendar) {
        let practised = Set(days.map { calendar.startOfDay(for: $0) })
        let todayStart = calendar.startOfDay(for: today)
        practisedToday = practised.contains(todayStart)

        var length = 0
        var day = practisedToday ? todayStart : calendar.date(byAdding: .day, value: -1, to: todayStart)!
        while practised.contains(day) {
            length += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        self.length = length

        let weekStart = calendar.dateInterval(of: .weekOfYear, for: todayStart)?.start ?? todayStart
        week = (0..<7).map { offset in
            let date = calendar.startOfDay(for: calendar.date(byAdding: .day, value: offset, to: weekStart)!)
            return Day(
                date: date,
                practised: practised.contains(date),
                isToday: date == todayStart,
                isFuture: date > todayStart
            )
        }
    }
}

/// What to improve after an exam, from its result: the parts of the material the mistakes came from.
public struct ExamReview: Hashable, Sendable {
    public enum Area: Hashable, Sendable {
        /// Strategy flashcards: the hands of one category answered wrong or too late, in exam order.
        case strategy(StrategySituation.Category, missed: [StrategySituation])
        /// Deviations: the situations of one group answered wrong or too late, in exam order.
        case deviations(DeviationSituation.Group, missed: [DeviationSituation])
        /// Deck countdown: running count checks during the deck answered wrong or too late.
        case countChecks(missed: Int)
        /// Deck countdown: the count after the deck.
        case finalCount
        /// Deck countdown: the group of the hidden card.
        case hiddenCard
        /// Count to bet: one step of the flow answered wrong or too late.
        case countToBet(CountToBetDrill.Step, missed: Int)
        /// Casino table: one kind of answer (bets, plays, insurance, running or true count checks) wrong or late.
        case table(CasinoTableDrill.Kind, missed: Int)
    }

    /// In the order strategy categories (chart order), deviation groups, count checks, final count, hidden card,
    /// the steps of count to bet in flow order, then the casino table's kinds of answer.
    public let areas: [Area]

    /// - Parameter situations: The strategy situations of the user's rules, to name the hands missed.
    public init(
        result: ExamResult,
        situations: [StrategySituation],
        deviations: [DeviationSituation] = Curriculum.standardDeviations
    ) {
        let byID = Dictionary(situations.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let missed = result.mistakes.compactMap { byID[$0] }
        var areas: [Area] = StrategySituation.Category.allCases.compactMap { category in
            let hands = missed.filter { $0.category == category }
            return hands.isEmpty ? nil : .strategy(category, missed: hands)
        }
        let deviationsByID = Dictionary(deviations.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let missedDeviations = result.mistakes.compactMap { deviationsByID[$0] }
        areas += DeviationSituation.Group.allCases.compactMap { group in
            let missed = missedDeviations.filter { $0.group == group }
            return missed.isEmpty ? nil : .deviations(group, missed: missed)
        }
        let checks = result.mistakes.count { $0 == DeckCountdownDrill.checkItem }
        if checks > 0 { areas.append(.countChecks(missed: checks)) }
        if result.mistakes.contains(DeckCountdownDrill.countItem) { areas.append(.finalCount) }
        if result.mistakes.contains(DeckCountdownDrill.hiddenCardItem) { areas.append(.hiddenCard) }
        for step in CountToBetDrill.Step.allCases {
            let missed = result.mistakes.count { $0 == step.item }
            if missed > 0 { areas.append(.countToBet(step, missed: missed)) }
        }
        for kind in CasinoTableDrill.Kind.allCases {
            let missed = result.mistakes.count { $0 == kind.item }
            if missed > 0 { areas.append(.table(kind, missed: missed)) }
        }
        self.areas = areas
    }

    /// The practice session that works on the areas: flashcards of the missed categories, the deviations drill
    /// (where missed items come back first), the deck countdown for the end of the deck, the running count for
    /// checks alone, for count to bet the drill of its first missed step, or the table itself; `nil` with nothing to
    /// improve.
    public var practice: PracticeSetup? {
        let categories = Set(
            areas.compactMap { area -> StrategySituation.Category? in
                if case .strategy(let category, _) = area { category } else { nil }
            })
        if !categories.isEmpty { return PracticeSetup(drill: .strategyFlashcards, categories: categories) }
        if areas.contains(where: { if case .deviations = $0 { true } else { false } }) {
            return PracticeSetup(drill: .deviations)
        }
        if areas.contains(.finalCount) || areas.contains(.hiddenCard) { return PracticeSetup(drill: .deckCountdown) }
        for area in areas {
            if case .countToBet(let step, _) = area { return PracticeSetup(drill: step.practiceDrill) }
            if case .table = area { return PracticeSetup(drill: .casinoTable) }
        }
        if !areas.isEmpty { return PracticeSetup(drill: .runningCount) }
        return nil
    }
}
