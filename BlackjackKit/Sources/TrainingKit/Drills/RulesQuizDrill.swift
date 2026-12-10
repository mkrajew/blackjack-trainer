import BlackjackCore
import Foundation

/// Chapter 1's rules quiz: multiple choice questions about hands, rounds and the dealer, generated from the engine.
///
/// Every right answer is computed by BlackjackCore: hand totals by ``Hand``, results by a real ``Round`` and
/// ``Round/settlement(of:bet:against:blackjackPayout:)``, the dealer's draw by ``RuleSet/dealerHits(_:)`` and
/// allowed actions by ``RuleSet/allowedActions(for:handsOnSpot:)``. Questions have up to four options with exactly
/// one right; topics grow with the level and there is no time limit (D18 C4).
public struct RulesQuizDrill: Drill {
    public enum Topic: String, CaseIterable, Codable, Hashable, Sendable {
        case hardTotal, softTotal, blackjack, bust
        /// Who wins a finished round and how much, for a bet of ``RulesQuizDrill/bet``.
        case roundResult
        /// Whether the dealer must draw.
        case dealerAction
        /// Which of the offered actions the player may take now.
        case allowedAction
    }

    /// What a hand is worth.
    public enum HandValue: Hashable, Sendable {
        case total(Int, soft: Bool)
        case blackjack
        case bust

        public init(_ hand: Hand) {
            if hand.isBlackjack {
                self = .blackjack
            } else if hand.isBusted {
                self = .bust
            } else {
                self = .total(hand.total, soft: hand.isSoft)
            }
        }
    }

    /// What the question shows.
    public enum Situation: Hashable, Sendable {
        /// "What is this hand?"
        case hand(Hand)
        /// "What does the player win or lose?" A doubled or surrendered hand says so.
        case round(player: Hand, dealer: Hand, bet: Double)
        /// "Does the dealer hit or stand?"
        case dealer(Hand)
        /// "Which of these can you do now?" More than one hand on the spot means the hand comes from a split.
        case actions(Hand, handsOnSpot: Int)
    }

    public enum Option: Hashable, Sendable {
        case value(HandValue)
        /// The player's net result; negative for a loss.
        case net(Double)
        case dealerHits(Bool)
        case action(PlayerAction)
    }

    public struct Question: Hashable, Sendable {
        public var topic: Topic
        public var situation: Situation
        public var options: [Option]
    }

    public typealias Answer = Option
    /// The right option.
    public typealias Feedback = Option

    /// D18 C4: hard totals; then soft totals, blackjack and bust; then round results; then the dealer and allowed
    /// actions.
    public static let ladder: [[Topic]] = [
        [.hardTotal],
        [.hardTotal, .softTotal, .blackjack, .bust],
        [.hardTotal, .softTotal, .blackjack, .bust, .roundResult],
        Topic.allCases,
    ]

    public static let bet: Double = 10
    public static let optionCount = 4

    public let kind = DrillKind.rulesQuiz
    public var level: Int
    public var levelCount: Int { Self.ladder.count }
    public let advisor: StrategyAdvisor
    private var generator: SeededGenerator

    public var rules: RuleSet { advisor.rules }

    /// - Parameter advisor: The rules, and the basic strategy the player follows in generated rounds.
    public init(advisor: StrategyAdvisor, level: Int = 1, seed: UInt64) {
        self.advisor = advisor
        self.level = level
        self.generator = SeededGenerator(seed: seed)
    }

    public static func item(for topic: Topic) -> String { "rules:\(topic.rawValue)" }

    public mutating func nextStep() -> DrillStep<Question>? {
        let topic = generator.pick(Self.ladder[level.clamped(to: levels) - 1])
        return .ask(DrillPrompt(question(about: topic), item: Self.item(for: topic)))
    }

    public func evaluate(_ answer: Option?, to question: Question) -> DrillEvaluation<Option> {
        let right = rightOption(for: question)
        return DrillEvaluation(correct: answer == right, feedback: right)
    }

    /// The one right option, from the engine.
    public func rightOption(for question: Question) -> Option {
        switch question.situation {
        case .hand(let hand):
            return .value(HandValue(hand))
        case .round(let player, let dealer, let bet):
            return .net(
                Round.settlement(of: player, bet: bet, against: dealer, blackjackPayout: rules.blackjackPayout).net
            )
        case .dealer(let hand):
            return .dealerHits(rules.dealerHits(hand))
        case .actions(let hand, let handsOnSpot):
            let allowed = rules.allowedActions(for: hand, handsOnSpot: handsOnSpot)
            return question.options.first { option in allowed.contains { option == .action($0) } }!
        }
    }

    /// A new question about this topic.
    mutating func question(about topic: Topic) -> Question {
        switch topic {
        case .hardTotal:
            let hand = randomHand { !$0.contains(where: { $0.rank == .ace }) && !Hand($0).isBusted }
            let total = hand.total
            let near = (max(4, total - 3)...min(21, total + 3)).map { Option.value(.total($0, soft: false)) }
            return question(topic, .hand(hand), right: .value(.total(total, soft: false)), wrong: near)
        case .softTotal:
            let hand = randomHand { Hand($0).isSoft && !Hand($0).isBlackjack && $0.count { $0.rank == .ace } == 1 }
            let total = hand.total
            let wrong: [HandValue] = [
                .total(total, soft: false), .total(total - 10, soft: false), .total(total - 1, soft: true),
                .total(total + 1, soft: true),
            ]
            return question(
                topic,
                .hand(hand),
                right: .value(.total(total, soft: true)),
                wrong: wrong.filter { $0 != .total(22, soft: true) }.map(Option.value)
            )
        case .blackjack:
            let hand = Hand(generator.shuffled([generator.card(.ace), generator.card(.ten)]))
            let wrong: [HandValue] = [.total(21, soft: true), .total(11, soft: false), .total(21, soft: false), .bust]
            return question(topic, .hand(hand), right: .value(.blackjack), wrong: wrong.map(Option.value))
        case .bust:
            let hand = randomHand { $0.count == 3 && Hand($0).isBusted }
            let wrong: [HandValue] = [.total(19, soft: false), .total(20, soft: false), .total(21, soft: false)]
            return question(topic, .hand(hand), right: .value(.bust), wrong: wrong.map(Option.value))
        case .roundResult:
            let (player, dealer) = finishedRound()
            let bet = Self.bet
            let ratio = rules.blackjackPayout.ratio
            let nets = [
                bet * Double(ratio.numerator) / Double(ratio.denominator), bet, 0, -bet / 2, -bet, 2 * bet, -2 * bet,
            ]
            let situation = Situation.round(player: player, dealer: dealer, bet: bet)
            let right = rightOption(for: Question(topic: topic, situation: situation, options: []))
            return question(topic, situation, right: right, wrong: nets.map(Option.net))
        case .dealerAction:
            let forcedSoft17 = generator.uniform(below: 4) == 0
            let hand =
                forcedSoft17
                ? Hand(generator.shuffled([generator.card(.ace), generator.card(value: 6)]))
                : randomHand { (12...21).contains(Hand($0).total) && !Hand($0).isBlackjack }
            return Question(topic: topic, situation: .dealer(hand), options: [.dealerHits(true), .dealerHits(false)])
        case .allowedAction:
            return allowedActionQuestion()
        }
    }

    /// The right option and up to three distinct wrong ones from `wrong`, in random order.
    private mutating func question(_ topic: Topic, _ situation: Situation, right: Option, wrong: [Option]) -> Question {
        var seen: Set<Option> = [right]
        let distinct = wrong.filter { seen.insert($0).inserted }
        let options = [right] + generator.shuffled(distinct).prefix(Self.optionCount - 1)
        return Question(topic: topic, situation: situation, options: generator.shuffled(options))
    }

    /// Two or three random cards that pass the test.
    private mutating func randomHand(where accepts: ([Card]) -> Bool) -> Hand {
        var cards: [Card]
        repeat {
            cards = (0..<generator.int(in: 2...3)).map { _ in generator.card(value: generator.int(in: 1...10)) }
        } while !accepts(cards)
        return Hand(cards)
    }

    /// A round dealt from a fresh shoe and played by basic strategy, again until it needs no split.
    private mutating func finishedRound() -> (player: Hand, dealer: Hand) {
        var round: Round
        repeat {
            let shoe = Shoe(decks: rules.decks, generator: SeededGenerator(seed: generator.next()))
            round = try! Round(rules: rules, shoe: shoe, bets: [Self.bet])
            if round.phase == .insurance { try! round.resolveInsurance() }
            while case .player = round.phase {
                let action = advisor.action(for: round.spots[0].hands[0].hand, dealerUpCard: round.dealerUpCard.rank)
                if action == .split { break }
                try! round.perform(action)
            }
        } while round.phase != .finished
        return (round.spots[0].hands[0].hand, round.dealer)
    }

    /// One allowed action among actions that are not allowed. Double, split and surrender are preferred as the
    /// right answer, so it is not always "hit".
    private mutating func allowedActionQuestion() -> Question {
        let special: [PlayerAction] = [.hit, .double, .split, .surrender]
        var hand: Hand
        var handsOnSpot: Int
        var yes: [PlayerAction]
        var no: [PlayerAction]
        repeat {
            handsOnSpot = generator.int(in: 1...2)
            let cards = (0..<generator.int(in: 2...3)).map { _ in generator.card(value: generator.int(in: 1...10)) }
            hand = Hand(cards, isFromSplit: handsOnSpot > 1)
            let allowed = rules.allowedActions(for: hand, handsOnSpot: handsOnSpot)
            yes = special.filter(allowed.contains)
            no = special.filter { !allowed.contains($0) }
        } while hand.isBlackjack || yes.isEmpty || no.isEmpty
        let preferred = yes.filter { $0 != .hit }
        let right = generator.pick(preferred.isEmpty ? yes : preferred)
        return Question(
            topic: .allowedAction,
            situation: .actions(hand, handsOnSpot: handsOnSpot),
            options: generator.shuffled([right] + no).map(Option.action)
        )
    }
}
