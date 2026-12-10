import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Card values")
struct CardValuesDrillTests {
    let date = Date(timeIntervalSince1970: 1_800_000_000)

    func prompt(_ drill: inout CardValuesDrill) -> DrillPrompt<CardValuesDrill.Question> {
        guard case .ask(let prompt) = drill.nextStep() else { fatalError("Card values only asks") }
        return prompt
    }

    @Test("The ladder follows D18 C3")
    func ladder() {
        #expect(CardValuesDrill.ladder == [.seconds(5), .seconds(3), .seconds(2), .milliseconds(1500), .seconds(1)])
        for level in 1...5 {
            var drill = CardValuesDrill(level: level, seed: 1)
            #expect(prompt(&drill).timeLimit == TimeLimit(CardValuesDrill.ladder[level - 1]))
        }
        var high = CardValuesDrill(level: 7, seed: 1)
        #expect(prompt(&high).timeLimit == TimeLimit(.seconds(1)))
    }

    @Test("Hi-Lo: choices +1, 0, −1; every card's tag is the system's; a deck comes in shuffled")
    func hiLo() {
        var drill = CardValuesDrill(seed: 4)
        #expect(drill.choices == [1, 0, -1])
        var cards: [Card] = []
        for _ in 0..<52 {
            let prompt = prompt(&drill)
            let card = prompt.question.card
            cards.append(card)
            #expect(prompt.question.choices == [1, 0, -1])
            #expect(prompt.item == "hi-lo:\(card.rank.code)")
            let tag = CountingSystem.hiLo.tag(for: card.rank)
            let evaluation = drill.evaluate(tag, to: prompt.question)
            #expect(evaluation == DrillEvaluation(correct: true, feedback: .init(tag: tag)))
            #expect(!drill.evaluate(tag + 1, to: prompt.question).correct)
            #expect(!drill.evaluate(nil, to: prompt.question).correct)
            drill.answered(prompt.question, correct: true, at: date)
        }
        #expect(Set(cards) == Set(Card.deck))
        #expect(cards != Card.deck.reversed())
        #expect(Set((0..<52).map { _ in prompt(&drill).question.card }) == Set(Card.deck))
    }

    @Test("A missed rank comes back after 3 to 5 other cards", arguments: 0..<20)
    func missedRankReturns(seed: UInt64) {
        var drill = CardValuesDrill(seed: seed)
        let missed = prompt(&drill).question
        drill.answered(missed, correct: false, at: date)
        let next = (0..<6).map { _ in prompt(&drill).question.card }
        let back = next.indices.first { index in
            next[index].rank == missed.card.rank && (3...5).contains(index)
        }
        #expect(back != nil)
    }

    @Test("Half-point systems work: their tags are the choices and the answers")
    func halfPoints() {
        var drill = CardValuesDrill(system: halvesSystem, seed: 2)
        #expect(drill.choices == [1.5, 1, 0.5, 0, -0.5, -1])
        for _ in 0..<52 {
            let question = prompt(&drill).question
            #expect(drill.evaluate(halvesSystem.tag(for: question.card.rank), to: question).correct)
        }
    }

    @Test("A seed replays the same cards")
    func replay() {
        var first = CardValuesDrill(seed: 9)
        var second = CardValuesDrill(seed: 9)
        #expect((0..<30).map { _ in prompt(&first) } == (0..<30).map { _ in prompt(&second) })
    }
}
