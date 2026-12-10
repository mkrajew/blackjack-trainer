import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Rules quiz")
struct RulesQuizDrillTests {
    typealias Quiz = RulesQuizDrill
    static let advisor = try! StrategyAdvisor(rules: .standard, countingSystem: nil)

    func prompt(_ drill: inout Quiz) -> DrillPrompt<Quiz.Question> {
        guard case .ask(let prompt) = drill.nextStep() else { fatalError("The quiz only asks") }
        return prompt
    }

    /// Exactly one option is right, the options are distinct, and the drill agrees.
    func checkOptions(_ question: Quiz.Question, _ drill: Quiz) {
        let right = drill.rightOption(for: question)
        #expect(question.options.count { $0 == right } == 1)
        #expect(Set(question.options).count == question.options.count)
        #expect(question.options.count >= 2 && question.options.count <= Quiz.optionCount)
        #expect(drill.evaluate(right, to: question) == DrillEvaluation(correct: true, feedback: right))
        for wrong in question.options where wrong != right {
            #expect(!drill.evaluate(wrong, to: question).correct)
        }
        #expect(!drill.evaluate(nil, to: question).correct)
    }

    @Test("The ladder follows D18 C4; there is no time limit")
    func ladder() {
        #expect(Quiz.ladder[0] == [.hardTotal])
        #expect(Quiz.ladder[1] == [.hardTotal, .softTotal, .blackjack, .bust])
        #expect(Quiz.ladder[2] == [.hardTotal, .softTotal, .blackjack, .bust, .roundResult])
        #expect(Quiz.ladder[3] == Quiz.Topic.allCases)
        for level in 1...4 {
            var drill = Quiz(advisor: Self.advisor, level: level, seed: UInt64(level))
            let topics = Set(
                (0..<200).map { _ in prompt(&drill) }.map { prompt in
                    #expect(prompt.timeLimit == nil)
                    #expect(prompt.item == Quiz.item(for: prompt.question.topic))
                    return prompt.question.topic
                })
            #expect(topics == Set(Quiz.ladder[level - 1]))
        }
        #expect(Quiz(advisor: Self.advisor, level: 9, seed: 1).levelCount == 4)
    }

    @Test("Every topic: one right option among distinct ones, computed by the engine", arguments: Quiz.Topic.allCases)
    func everyTopic(topic: Quiz.Topic) {
        var drill = Quiz(advisor: Self.advisor, level: 4, seed: 17)
        for _ in 0..<150 {
            let question = drill.question(about: topic)
            #expect(question.topic == topic)
            checkOptions(question, drill)
            let right = drill.rightOption(for: question)
            switch (topic, question.situation) {
            case (.hardTotal, .hand(let hand)):
                #expect(!hand.isSoft && !hand.isBusted && hand.cards.allSatisfy { $0.rank != .ace })
                #expect(right == .value(.total(hand.total, soft: false)))
                #expect(question.options.count == 4)
            case (.softTotal, .hand(let hand)):
                #expect(hand.isSoft && !hand.isBlackjack)
                #expect(right == .value(.total(hand.total, soft: true)))
                #expect(question.options.count == 4)
            case (.blackjack, .hand(let hand)):
                #expect(hand.isBlackjack)
                #expect(right == .value(.blackjack))
            case (.bust, .hand(let hand)):
                #expect(hand.isBusted && hand.cards.count == 3)
                #expect(right == .value(.bust))
            case (.roundResult, .round(let player, let dealer, let bet)):
                #expect(bet == Quiz.bet)
                let (_, net) = Round.settlement(of: player, bet: bet, against: dealer, blackjackPayout: .threeToTwo)
                #expect(right == .net(net))
                #expect(question.options.count == 4)
                if player.isBusted { #expect(net < 0) }
                if dealer.isBusted && !player.isBusted && !player.isSurrendered { #expect(net > 0) }
            case (.dealerAction, .dealer(let hand)):
                #expect(right == .dealerHits(RuleSet.standard.dealerHits(hand)))
                #expect(question.options == [.dealerHits(true), .dealerHits(false)])
            case (.allowedAction, .actions(let hand, let handsOnSpot)):
                let allowed = RuleSet.standard.allowedActions(for: hand, handsOnSpot: handsOnSpot)
                let offered = question.options.compactMap { option -> PlayerAction? in
                    if case .action(let action) = option { action } else { nil }
                }
                #expect(offered.count == question.options.count)
                #expect(offered.count { allowed.contains($0) } == 1)
                #expect(!offered.contains(.stand))
            default:
                Issue.record("\(topic) asked about \(question.situation)")
            }
        }
    }

    @Test("Generated rounds cover every kind of result")
    func roundResults() {
        var drill = Quiz(advisor: Self.advisor, level: 3, seed: 5)
        let nets = Set((0..<600).map { _ in drill.rightOption(for: drill.question(about: .roundResult)) })
        #expect(nets == [.net(15), .net(10), .net(0), .net(-5), .net(-10), .net(20), .net(-20)])
    }

    @Test("Soft 17 comes up for the dealer, and both answers occur")
    func dealerAnswers() {
        var drill = Quiz(advisor: Self.advisor, level: 4, seed: 6)
        let hands = (0..<200).map { _ in drill.question(about: .dealerAction) }
        #expect(
            hands.contains { question in
                if case .dealer(let hand) = question.situation { hand.isSoft && hand.total == 17 } else { false }
            })
        #expect(Set(hands.map(drill.rightOption(for:))) == [.dealerHits(true), .dealerHits(false)])
    }

    @Test("A 6:5 table pays 12 for a blackjack on a bet of 10")
    func sixToFive() throws {
        var rules = RuleSet.standard
        rules.blackjackPayout = .sixToFive
        let advisor = try StrategyAdvisor(rules: rules, countingSystem: nil)
        var drill = Quiz(advisor: advisor, level: 3, seed: 2)
        let nets = Set((0..<600).map { _ in drill.rightOption(for: drill.question(about: .roundResult)) })
        #expect(nets.contains(.net(12)))
        #expect(!nets.contains(.net(15)))
    }

    @Test("Hand values come from the engine")
    func handValues() {
        #expect(Quiz.HandValue(Hand([card("Ah"), card("Kd")])) == .blackjack)
        #expect(Quiz.HandValue(Hand([card("Th"), card("6d"), card("8c")])) == .bust)
        #expect(Quiz.HandValue(Hand([card("Ah"), card("6d")])) == .total(17, soft: true))
        #expect(Quiz.HandValue(Hand([card("Th"), card("7d")])) == .total(17, soft: false))
        #expect(Quiz.HandValue(Hand([card("Ah"), card("Kd")], isFromSplit: true)) == .total(21, soft: true))
    }

    @Test("A seed replays the same questions")
    func replay() {
        var first = Quiz(advisor: Self.advisor, level: 4, seed: 12)
        var second = Quiz(advisor: Self.advisor, level: 4, seed: 12)
        #expect((0..<50).map { _ in prompt(&first) } == (0..<50).map { _ in prompt(&second) })
    }

    @Test("A session of ten questions answered right")
    func session() async {
        let quiz = Quiz(advisor: Self.advisor, level: 4, seed: 3)
        let session = TrainingSession(
            drill: quiz,
            questionLimit: DrillKind.rulesQuiz.questionsPerSession,
            clock: ManualClock().clock
        )
        let summary = await runSession(session) { quiz.rightOption(for: $0.question) }
        #expect(summary?.records.count == 10)
        #expect(summary?.accuracy == 1)
    }
}
