import BlackjackCore
import Foundation

/// Chapter 1 flashcards: a two-card hand against a dealer up card; the answer is the basic strategy play.
///
/// Every question is a concrete hand for one ``StrategySituation`` (T-6 or 9-7 for hard 16). The right play, its
/// chart row and cell come from ``StrategyAdvisor``. Categories join as the previous one is mastered and the
/// ``ReviewScheduler`` picks the situation, so missed hands come back soon (D18 C1, B4). The level sets the time
/// limit and whether the total is shown (D18 C2).
public struct StrategyFlashcardsDrill: Drill {
    public struct Level: Hashable, Sendable {
        /// Show the hand's total under the cards, e.g. "Soft 17".
        public var showsTotal: Bool
        public var timeLimit: Duration
    }

    /// Which situations to ask.
    public enum Selection: Hashable, Sendable {
        /// Hard hands first; soft hands, pairs and surrender join one by one once the category before is 90 %
        /// mastered (D18 C1). The scheduler picks.
        case progressive
        /// Only these categories; the scheduler picks (practice with custom settings).
        case categories(Set<StrategySituation.Category>)
        /// Uniformly at random from these categories, whatever the mastery (an exam).
        case random(Set<StrategySituation.Category>)
    }

    public struct Question: Hashable, Sendable {
        public var situation: StrategySituation
        /// The player's two cards.
        public var cards: [Card]
        public var dealerUpCard: Card
        public var showsTotal: Bool

        public var hand: Hand { Hand(cards) }
    }

    public typealias Answer = PlayerAction

    /// The right play and the chart cell it comes from, to highlight in the chart fragment.
    public struct Feedback: Hashable, Sendable {
        public var action: PlayerAction
        public var row: StrategyChart.Row
        public var code: StrategyChart.Code
    }

    /// D18 C2: total shown at 10 s and 7 s, then hidden at 7, 5 and 3 s.
    public static let ladder = [
        Level(showsTotal: true, timeLimit: .seconds(10)),
        Level(showsTotal: true, timeLimit: .seconds(7)),
        Level(showsTotal: false, timeLimit: .seconds(7)),
        Level(showsTotal: false, timeLimit: .seconds(5)),
        Level(showsTotal: false, timeLimit: .seconds(3)),
    ]

    /// Share of a category mastered before the next one joins (D18 C1).
    public static let categoryMilestone = 0.9

    public let kind = DrillKind.strategyFlashcards
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let advisor: StrategyAdvisor
    public let selection: Selection
    /// Every situation of the advisor's chart.
    public let situations: [StrategySituation]
    /// The scheduler, with the mastery book updated by this session's answers.
    public private(set) var scheduler: ReviewScheduler
    private var generator: SeededGenerator
    private var date: Date
    private var lastSituation: StrategySituation?

    /// - Parameters:
    ///   - book: What the user has mastered so far.
    ///   - date: Now; decides which situations are due. Later answers move it on.
    ///   - seed: Replays the same questions for the same answers.
    public init(
        advisor: StrategyAdvisor,
        selection: Selection = .progressive,
        book: MasteryBook = MasteryBook(),
        level: Int = 1,
        date: Date,
        seed: UInt64
    ) {
        self.advisor = advisor
        self.selection = selection
        self.situations = StrategySituation.all(in: advisor.chart)
        self.level = level
        self.date = date
        self.scheduler = ReviewScheduler(book: book, generator: SeededGenerator(seed: seed))
        self.generator = SeededGenerator(seed: ~seed)
    }

    public var currentLevel: Level { Self.ladder[level.clamped(to: levels) - 1] }

    /// The categories questions come from now, in the order they join.
    public var activeCategories: [StrategySituation.Category] {
        switch selection {
        case .progressive:
            var active: [StrategySituation.Category] = []
            for category in StrategySituation.Category.allCases {
                active.append(category)
                let ids = situations.filter { $0.category == category }.map(\.id)
                if scheduler.book.masteredShare(of: ids) < Self.categoryMilestone { break }
            }
            return active
        case .categories(let categories), .random(let categories):
            return StrategySituation.Category.allCases.filter(categories.contains)
        }
    }

    public mutating func nextStep() -> DrillStep<Question>? {
        let active = Set(activeCategories)
        let candidates = situations.filter { active.contains($0.category) }
        guard !candidates.isEmpty else { return nil }
        let situation: StrategySituation
        if case .random = selection {
            let others = candidates.filter { $0 != lastSituation }
            situation = generator.pick(others.isEmpty ? candidates : others)
        } else {
            let id = scheduler.next(from: candidates.map(\.id), at: date)
            situation = candidates.first { $0.id == id }!
        }
        lastSituation = situation
        let question = Question(
            situation: situation,
            cards: Self.cards(for: situation.row, using: &generator),
            dealerUpCard: generator.card(situation.dealer),
            showsTotal: currentLevel.showsTotal
        )
        return .ask(DrillPrompt(question, item: situation.id, timeLimit: TimeLimit(currentLevel.timeLimit)))
    }

    public func evaluate(_ answer: PlayerAction?, to question: Question) -> DrillEvaluation<Feedback> {
        let advice = advisor.advice(for: question.hand, dealerUpCard: question.dealerUpCard.rank)
        return DrillEvaluation(
            correct: answer == advice.action,
            feedback: Feedback(action: advice.action, row: advice.row, code: advice.code)
        )
    }

    public mutating func answered(_ question: Question, correct: Bool, at date: Date) {
        scheduler.record(question.situation.id, correct: correct, at: date)
        self.date = date
    }

    /// Two cards that make this row: two different values for a hard total (no ace, so it is not soft), an ace and
    /// a card for a soft total, two cards of the rank for a pair (any two ten-valued cards for tens).
    static func cards(for row: StrategyChart.Row, using generator: inout SeededGenerator) -> [Card] {
        switch row {
        case .hard(let total):
            let splits = (2...9).filter { $0 < total - $0 && total - $0 <= 10 }
            let low = generator.pick(splits)
            return generator.shuffled([generator.card(value: low), generator.card(value: total - low)])
        case .soft(let total):
            return generator.shuffled([generator.card(.ace), generator.card(value: total - 11)])
        case .pair(let rank):
            return [generator.card(rank), generator.card(rank)]
        }
    }
}
