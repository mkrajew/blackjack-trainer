import BlackjackCore
import Foundation

/// Chapter 4 flashcards: a hand, the dealer's up card and a true count; the answer is the play at that count, or
/// whether to take insurance (D21).
///
/// Every right answer comes from ``StrategyAdvisor`` with its ``DeviationSet`` (D4, D16). The drill only chooses
/// the situation and a true count on the situation's side of the index; the level sets the time limit, whether the
/// total is shown and how far from the index the count may be.
public struct DeviationsDrill: Drill {
    public struct Level: Hashable, Sendable {
        public var showsTotal: Bool
        public var timeLimit: Duration
        /// How far from the border the true count may be: `index … index + spread − 1` at or above,
        /// `index − spread … index − 1` below.
        public var spread: Int
    }

    public enum Selection: Hashable, Sendable {
        /// The groups join one by one once the group before is 90 % mastered; the scheduler picks.
        case progressive
        /// Every situation once, in random order, whatever the mastery (an exam).
        case random
    }

    public struct Question: Hashable, Sendable {
        public var situation: DeviationSituation
        /// The floored true count at the table.
        public var trueCount: Int
        /// The player's cards: three when surrender would otherwise preempt the play asked about.
        public var cards: [Card]
        public var dealerUpCard: Card
        public var showsTotal: Bool

        public var hand: Hand { Hand(cards) }
        public var isInsurance: Bool { situation.subject == .insurance }
    }

    public enum Answer: Hashable, Sendable {
        case play(PlayerAction)
        /// `true` to take insurance.
        case insurance(Bool)
    }

    /// The right answer and the rule behind it, e.g. "Basic strategy says hit, but at TC 0 or higher you stand".
    public struct Feedback: Hashable, Sendable {
        /// Right at the asked true count.
        public var answer: Answer
        /// What basic strategy does, whatever the count.
        public var basic: Answer
        /// What the deviation does instead.
        public var departure: Answer
        /// The side of the index on which the deviation applies; on the other one basic strategy does.
        public var departureSide: DeviationSituation.Side
        public var index: Int
        public var trueCount: Int

        /// The asked true count calls for the deviation, not for basic strategy.
        public var isDeviation: Bool { answer != basic }
    }

    /// D21.
    public static let ladder = [
        Level(showsTotal: true, timeLimit: .seconds(10), spread: 3),
        Level(showsTotal: true, timeLimit: .seconds(8), spread: 2),
        Level(showsTotal: false, timeLimit: .seconds(7), spread: 2),
        Level(showsTotal: false, timeLimit: .seconds(5), spread: 2),
        Level(showsTotal: false, timeLimit: .seconds(4), spread: 1),
    ]

    /// Share of a group mastered before the next one joins (D21).
    public static let groupMilestone = 0.9

    public let kind = DrillKind.deviations
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let advisor: StrategyAdvisor
    public let selection: Selection
    /// Both sides of every deviation of the advisor's set.
    public let situations: [DeviationSituation]
    public private(set) var scheduler: ReviewScheduler
    private var generator: SeededGenerator
    private var date: Date
    /// What is left to ask in a random selection.
    private var queue: [DeviationSituation] = []

    /// - Parameters:
    ///   - advisor: Must have a deviation set.
    ///   - book: What the user has mastered so far.
    ///   - date: Now; decides which situations are due.
    ///   - seed: Replays the same questions for the same answers.
    public init(
        advisor: StrategyAdvisor,
        selection: Selection = .progressive,
        book: MasteryBook = MasteryBook(),
        level: Int = 1,
        date: Date,
        seed: UInt64
    ) {
        guard let deviations = advisor.deviations else {
            preconditionFailure("The deviations drill needs an advisor with deviations")
        }
        self.advisor = advisor
        self.selection = selection
        self.situations = DeviationSituation.all(in: deviations, rules: advisor.rules)
        self.level = level
        self.date = date
        self.scheduler = ReviewScheduler(book: book, generator: SeededGenerator(seed: seed))
        self.generator = SeededGenerator(seed: ~seed)
    }

    public var currentLevel: Level { Self.ladder[level.clamped(to: levels) - 1] }

    /// The groups questions come from now, in the order they join.
    public var activeGroups: [DeviationSituation.Group] {
        let present = DeviationSituation.Group.allCases.filter { group in
            situations.contains { $0.group == group }
        }
        guard selection == .progressive else { return present }
        var active: [DeviationSituation.Group] = []
        for group in present {
            active.append(group)
            let ids = situations.filter { $0.group == group }.map(\.id)
            if scheduler.book.masteredShare(of: ids) < Self.groupMilestone { break }
        }
        return active
    }

    public mutating func nextStep() -> DrillStep<Question>? {
        guard let situation = nextSituation() else { return nil }
        let distance = generator.int(in: 0...(currentLevel.spread - 1))
        let trueCount =
            situation.side == .atOrAbove ? situation.index + distance : situation.index - 1 - distance
        let question = Question(
            situation: situation,
            trueCount: trueCount,
            cards: cards(for: situation.subject),
            dealerUpCard: generator.card(situation.subject.dealer),
            showsTotal: currentLevel.showsTotal
        )
        return .ask(DrillPrompt(question, item: situation.id, timeLimit: TimeLimit(currentLevel.timeLimit)))
    }

    private mutating func nextSituation() -> DeviationSituation? {
        switch selection {
        case .random:
            if queue.isEmpty { queue = generator.shuffled(situations) }
            return queue.popLast()
        case .progressive:
            let active = Set(activeGroups)
            let candidates = situations.filter { active.contains($0.group) }
            guard let id = scheduler.next(from: candidates.map(\.id), at: date) else { return nil }
            return candidates.first { $0.id == id }
        }
    }

    public func evaluate(_ answer: Answer?, to question: Question) -> DrillEvaluation<Feedback> {
        let index = question.situation.index
        let right = rightAnswer(to: question, trueCount: question.trueCount)
        let basic = rightAnswer(to: question, trueCount: nil)
        let atIndex = rightAnswer(to: question, trueCount: index)
        let departureSide: DeviationSituation.Side = atIndex != basic ? .atOrAbove : .below
        let departure = departureSide == .atOrAbove ? atIndex : rightAnswer(to: question, trueCount: index - 1)
        return DrillEvaluation(
            correct: answer == right,
            feedback: Feedback(
                answer: right,
                basic: basic,
                departure: departure,
                departureSide: departureSide,
                index: index,
                trueCount: question.trueCount
            )
        )
    }

    public mutating func answered(_ question: Question, correct: Bool, at date: Date) {
        scheduler.record(question.situation.id, correct: correct, at: date)
        self.date = date
    }

    private func rightAnswer(to question: Question, trueCount: Int?) -> Answer {
        if question.isInsurance {
            return .insurance(advisor.takesInsurance(trueCount: trueCount))
        }
        return .play(
            advisor.action(for: question.hand, dealerUpCard: question.dealerUpCard.rank, trueCount: trueCount))
    }

    /// Two cards for the row, as in chapter 1. A hard total that the table would let the player surrender is dealt
    /// as three cards, so that the stand or hit departure can come up. Insurance goes with any two cards that are
    /// not a blackjack.
    private mutating func cards(for subject: DeviationSituation.Subject) -> [Card] {
        switch subject {
        case .insurance:
            let total = generator.int(in: 12...19)
            return StrategyFlashcardsDrill.cards(for: .hard(total), using: &generator)
        case .play(let row, let dealer):
            if case .hard(let total) = row, surrenderPreempts(row, dealer: dealer) {
                return threeCards(totalling: total)
            }
            return StrategyFlashcardsDrill.cards(for: row, using: &generator)
        case .surrender(let row, _):
            return StrategyFlashcardsDrill.cards(for: row, using: &generator)
        }
    }

    /// With late surrender, either basic strategy or a surrender departure gives up this two-card hand.
    private func surrenderPreempts(_ row: StrategyChart.Row, dealer: Rank) -> Bool {
        guard advisor.rules.surrender == .late else { return false }
        if advisor.deviations?.surrender(row, dealer: dealer) != nil { return true }
        switch advisor.chart.code(row, dealer: dealer) {
        case .surrenderOrHit, .surrenderOrStand, .surrenderOrSplit: return true
        default: return false
        }
    }

    /// Three cards without an ace, so the total stays hard.
    private mutating func threeCards(totalling total: Int) -> [Card] {
        let values = 2...10
        let triples = values.flatMap { first in
            values.compactMap { second -> [Int]? in
                let third = total - first - second
                return values.contains(third) ? [first, second, third] : nil
            }
        }
        return generator.pick(triples).map { generator.card(value: $0) }
    }
}
