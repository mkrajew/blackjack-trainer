import BlackjackCore
import Foundation

/// Chapter 5's casino table (D22): the user bets, plays and counts at a table with virtual players.
///
/// The user joins mid-shoe and is told the running count. Each round: a count check on some rounds, the bet, the
/// deal card by card, insurance when the dealer shows an ace, the user's plays (splits included) and the dealer's
/// play, then the settlement. ``TableGame`` deals real ``Round``s from a real ``Shoe``; every expected answer comes
/// from the engine: the bet from the ramp at the true count before the round, a play from ``StrategyAdvisor`` at the
/// true count of the moment, insurance from ``StrategyAdvisor/takesInsurance(trueCount:)``, a count from
/// ``Counter`` and ``TrueCount`` (D4). After a wrong answer the round goes on with the user's play; after no answer,
/// with the right one. Every question carries the table as it stood, so a mistake can be shown again exactly.
public struct CasinoTableDrill: Drill {
    /// When the user learns about a mistake (D22 B).
    public enum FeedbackTiming: String, Hashable, Sendable, Codable {
        /// Right after the answer.
        case immediate
        /// When the round is settled, with every mistake of the round.
        case afterRound
        /// Only in the session summary.
        case afterSession
    }

    public struct Level: Hashable, Sendable {
        /// Virtual players next to the user.
        public var players: Int
        /// How long each card or play stays before the next.
        public var pace: Duration
        /// Time for a bet, insurance or a play; `nil` for no limit. Count checks have none (D18 C5).
        public var timeLimit: Duration?
        /// Hand totals and the bet ramp on screen.
        public var hints: Bool
        public var feedback: FeedbackTiming
        /// Rounds between two count checks.
        public var checkEvery: ClosedRange<Int>
        /// Checks may ask the true count as well as the running count.
        public var asksTrueCount: Bool
    }

    /// What a question asks; answers are recorded under its ``item``.
    public enum Kind: String, CaseIterable, Hashable, Sendable, Codable {
        case bet, insurance, play, runningCount, trueCount

        public var item: String { "table:\(rawValue)" }

        public var isCountCheck: Bool { self == .runningCount || self == .trueCount }

        public init?(item: String) {
            guard item.hasPrefix("table:") else { return nil }
            self.init(rawValue: String(item.dropFirst("table:".count)))
        }
    }

    public struct Question: Hashable, Sendable {
        public var kind: Kind
        /// The round the question belongs to, from 1. A count check comes before its round's bet.
        public var round: Int
        /// The table when the question was asked.
        public var table: TableSnapshot
        /// For a play: the hand, the dealer's up card and what the rules allow.
        public var turn: TableGame.UserTurn?
        public var hints: Bool
        public var feedback: FeedbackTiming
    }

    public enum Answer: Hashable, Sendable {
        /// The bet in units.
        case bet(Int)
        case insurance(Bool)
        case play(PlayerAction)
        /// A running count or a true count.
        case count(Double)
    }

    public struct Feedback: Hashable, Sendable {
        public var kind: Kind
        /// The right answer.
        public var answer: Answer
        /// The engine's running count and floored true count when the question was asked.
        public var runningCount: Double
        public var trueCount: Int
        /// For a play: the chart cell and any deviation behind the right play.
        public var advice: StrategyAdvisor.Advice?

        public init(
            kind: Kind, answer: Answer, runningCount: Double, trueCount: Int, advice: StrategyAdvisor.Advice? = nil
        ) {
            self.kind = kind
            self.answer = answer
            self.runningCount = runningCount
            self.trueCount = trueCount
            self.advice = advice
        }

        /// Whether `answer` is right. Also used to grade a replayed mistake against the stored right answer.
        public func isRight(_ given: Answer?) -> Bool { given == answer }
    }

    /// D22 B.
    public static let ladder = [
        Level(
            players: 1, pace: .milliseconds(1500), timeLimit: nil, hints: true, feedback: .immediate,
            checkEvery: 2...3, asksTrueCount: false),
        Level(
            players: 2, pace: .milliseconds(1200), timeLimit: .seconds(10), hints: true, feedback: .immediate,
            checkEvery: 2...4, asksTrueCount: true),
        Level(
            players: 3, pace: .seconds(1), timeLimit: .seconds(7), hints: false, feedback: .afterRound,
            checkEvery: 3...5, asksTrueCount: true),
        Level(
            players: 4, pace: .milliseconds(800), timeLimit: .seconds(5), hints: false, feedback: .afterRound,
            checkEvery: 3...5, asksTrueCount: true),
        Level(
            players: 5, pace: .milliseconds(600), timeLimit: .seconds(4), hints: false, feedback: .afterSession,
            checkEvery: 3...5, asksTrueCount: true),
    ]

    /// Rounds in a practice session (D22 C1).
    public static let roundsPerSession = 15
    /// How long a settled round stays before the next one.
    public static let settledPause = Duration.milliseconds(1500)
    /// How long the shuffle notice stays.
    public static let shufflePause = Duration.seconds(2)
    /// The user joins after at most this share of the shoe (D22 A1).
    public static let maximumJoinShare = 0.5

    public let kind = DrillKind.casinoTable
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let rules: RuleSet
    public let advisor: StrategyAdvisor
    public let ramp: BetRamp
    /// Rounds in the session.
    public let rounds: Int
    /// An exam: no hints, and a round with a mistake never waits for review (D22 E3).
    public let isExam: Bool
    public private(set) var game: TableGame
    private var generator: SeededGenerator
    private var stage = Stage.join
    private var roundsPlayed = 0
    /// The rounds with a check: fixed for an exam, otherwise drawn as the session goes.
    private var fixedChecks: Set<Int>?
    private var nextCheck = 0
    private var checkedRound = 0
    private var betRound = 0
    private var roundHasMistake = false
    private var answering = Feedback(kind: .bet, answer: .bet(1), runningCount: 0, trueCount: 0)

    private enum Stage: Hashable, Sendable {
        case join, betweenRounds, inRound
    }

    /// - Parameters:
    ///   - rounds: rounds in the session; the drill ends after the last one.
    ///   - checks: a fixed number of count checks spread over the rounds (the exam); `nil` draws them by the level.
    ///   - isExam: no hints and no pause for a round's mistakes.
    public init(
        rules: RuleSet = .standard,
        system: CountingSystem = .hiLo,
        advisor: StrategyAdvisor,
        ramp: BetRamp = .standard,
        level: Int = 1,
        rounds: Int = Self.roundsPerSession,
        checks: Int? = nil,
        isExam: Bool = false,
        seed: UInt64
    ) {
        precondition(rounds > 0, "A table session needs a round")
        self.isExam = isExam
        self.rules = rules
        self.advisor = advisor
        self.ramp = ramp
        self.level = level
        self.rounds = rounds
        self.game = TableGame(rules: rules, system: system, advisor: advisor, generator: SeededGenerator(seed: seed))
        self.generator = SeededGenerator(seed: ~seed)
        let cards = rules.decks * Shoe.cardsPerDeck
        game.burn(generator.int(in: 0...Int(Double(cards) * Self.maximumJoinShare)))
        if let checks {
            fixedChecks = Self.spread(checks, over: rounds, using: &generator)
        } else {
            nextCheck = generator.int(in: currentLevel.checkEvery)
        }
    }

    public var currentLevel: Level { Self.ladder[level.clamped(to: levels) - 1] }

    /// The user's spot at a table of `players` virtual players: in the middle, so others act before and after.
    public static func userSpot(players: Int) -> Int { (players + 1) / 2 }

    public mutating func nextStep() -> DrillStep<Question>? {
        let level = currentLevel
        switch stage {
        case .join:
            stage = .betweenRounds
            let snapshot = game.emptySnapshot(
                seats: level.players + 1, userSpot: Self.userSpot(players: level.players),
                notice: .joined(runningCount: game.counter.runningCount))
            return .table(snapshot, duration: nil)
        case .betweenRounds:
            guard roundsPlayed < rounds else { return nil }
            let upcoming = roundsPlayed + 1
            if checkedRound < upcoming && betRound < upcoming && game.shuffleIfNeeded() {
                let snapshot = game.emptySnapshot(
                    seats: level.players + 1, userSpot: Self.userSpot(players: level.players),
                    notice: .shuffled(startingCount: game.counter.runningCount))
                return .table(snapshot, duration: Self.shufflePause)
            }
            if checkedRound < upcoming && betRound < upcoming {
                checkedRound = upcoming
                roundHasMistake = false
                if isCheckRound(upcoming) {
                    if fixedChecks == nil { nextCheck = upcoming + generator.int(in: level.checkEvery) }
                    let kind: Kind =
                        level.asksTrueCount && generator.uniform(below: 2) == 1 ? .trueCount : .runningCount
                    let value = kind == .trueCount ? Double(game.trueCount) : game.counter.runningCount
                    return ask(kind, answer: .count(value), round: upcoming, level: level)
                }
            }
            betRound = upcoming
            return ask(.bet, answer: .bet(ramp.units(for: game.trueCount)), round: upcoming, level: level)
        case .inRound:
            switch game.step() {
            case .frame(let frame):
                let duration: Duration? =
                    if frame.snapshot.isSettled {
                        roundHasMistake && level.feedback == .afterRound && !isExam ? nil : Self.settledPause
                    } else {
                        level.pace
                    }
                return .table(frame.snapshot, duration: duration)
            case .userInsurance:
                let takes = advisor.takesInsurance(trueCount: game.trueCount)
                return ask(.insurance, answer: .insurance(takes), round: game.roundNumber, level: level)
            case .userPlay(let turn):
                let advice = advisor.advice(
                    for: turn.hand, dealerUpCard: turn.dealerUpCard.rank, handsOnSpot: turn.handsOnSpot,
                    trueCount: game.trueCount)
                return ask(
                    .play, answer: .play(advice.action), round: game.roundNumber, level: level, turn: turn,
                    advice: advice)
            case .roundOver:
                roundsPlayed += 1
                stage = .betweenRounds
                return nextStep()
            }
        }
    }

    public func evaluate(_ answer: Answer?, to question: Question) -> DrillEvaluation<Feedback> {
        DrillEvaluation(correct: answering.isRight(answer), feedback: answering)
    }

    public mutating func answered(_ question: Question, answer: Answer?, correct: Bool, at date: Date) {
        if !correct { roundHasMistake = true }
        let right = answering.answer
        switch question.kind {
        case .bet:
            let units = if case .bet(let units) = answer { max(units, 1) } else { betUnits(right) }
            let level = currentLevel
            game.startRound(
                spots: level.players + 1, userSpot: Self.userSpot(players: level.players), userBet: units)
            stage = .inRound
        case .insurance:
            let takes = if case .insurance(let takes) = answer { takes } else { right == .insurance(true) }
            game.resolveInsurance(userTakes: takes)
        case .play:
            guard case .play(let fallback) = right else { return }
            let action = if case .play(let action) = answer { action } else { fallback }
            game.perform(action, fallback: fallback)
        case .runningCount, .trueCount:
            break
        }
    }

    // MARK: - Helpers

    private mutating func ask(
        _ kind: Kind, answer: Answer, round: Int, level: Level, turn: TableGame.UserTurn? = nil,
        advice: StrategyAdvisor.Advice? = nil
    ) -> DrillStep<Question> {
        answering = Feedback(
            kind: kind, answer: answer, runningCount: game.counter.runningCount, trueCount: game.trueCount,
            advice: advice)
        var table = game.snapshot
        if stage == .betweenRounds {
            table = game.emptySnapshot(
                seats: level.players + 1, userSpot: Self.userSpot(players: level.players), notice: nil)
            table.round = round
        }
        let question = Question(
            kind: kind, round: round, table: table, turn: turn, hints: level.hints && !isExam,
            feedback: isExam ? .afterSession : level.feedback)
        let limit = kind.isCountCheck ? nil : level.timeLimit.map { TimeLimit($0) }
        return .ask(DrillPrompt(question, item: kind.item, timeLimit: limit))
    }

    private func betUnits(_ answer: Answer) -> Int {
        if case .bet(let units) = answer { units } else { 1 }
    }

    private func isCheckRound(_ round: Int) -> Bool {
        if let fixedChecks { return fixedChecks.contains(round) }
        return round >= nextCheck
    }

    /// `count` rounds from 2 to `rounds`, one in each of `count` equal stretches, so checks come through the session.
    static func spread(_ count: Int, over rounds: Int, using generator: inout SeededGenerator) -> Set<Int> {
        let candidates = Array(2...max(rounds, 2))
        let count = min(count, candidates.count)
        guard count > 0 else { return [] }
        return Set(
            (0..<count).map { index in
                let low = index * candidates.count / count
                let high = (index + 1) * candidates.count / count - 1
                return candidates[generator.int(in: low...max(low, high))]
            })
    }
}
