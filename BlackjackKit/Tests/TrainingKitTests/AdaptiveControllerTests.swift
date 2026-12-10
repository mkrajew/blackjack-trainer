import Foundation
import Testing

@testable import TrainingKit

@Suite("Adaptive controller")
struct AdaptiveControllerTests {
    /// Feeds answers and returns the levels the controller changed to.
    func feed(_ controller: inout AdaptiveController, _ answers: [Bool]) -> [Int] {
        answers.compactMap { controller.record(correct: $0) }
    }

    func answers(right: Int, wrong: Int) -> [Bool] {
        Array(repeating: false, count: wrong) + Array(repeating: true, count: right)
    }

    @Test("Standard tuning per drill follows D18 A1")
    func standardTuning() {
        let flashcards = AdaptiveConfig(window: 20, raiseAt: 18, lowerBelow: 0.7, minAnswersToLower: 10)
        #expect(AdaptiveConfig.standard(for: .strategyFlashcards) == flashcards)
        #expect(AdaptiveConfig.standard(for: .hiLoValues) == flashcards)
        #expect(AdaptiveConfig.standard(for: .rulesQuiz) == flashcards)
        #expect(
            AdaptiveConfig.standard(for: .runningCount)
                == AdaptiveConfig(window: 10, raiseAt: 9, lowerBelow: 0.7, minAnswersToLower: 5)
        )
        #expect(
            AdaptiveConfig.standard(for: .deckCountdown)
                == AdaptiveConfig(window: 3, raiseAt: 3, lowerBelow: 0.5, minAnswersToLower: 3)
        )
    }

    @Test("Flashcards go up at 18 of 20 right, only with a full window")
    func raiseAtThreshold() {
        let config = AdaptiveConfig.standard(for: .strategyFlashcards)
        var seventeen = AdaptiveController(config: config, levels: 1...5)
        #expect(feed(&seventeen, answers(right: 17, wrong: 3)) == [])
        var eighteen = AdaptiveController(config: config, levels: 1...5)
        #expect(feed(&eighteen, Array(repeating: true, count: 18)) == [])
        #expect(feed(&eighteen, [false, false]) == [2])
        #expect(eighteen.state == .init(level: 2))
    }

    @Test("Flashcards go down below 70 %, only after 10 answers")
    func lowerAtThreshold() {
        let config = AdaptiveConfig.standard(for: .strategyFlashcards)
        let start = AdaptiveController.State(level: 3)
        var fewAnswers = AdaptiveController(config: config, levels: 1...5, state: start)
        #expect(feed(&fewAnswers, Array(repeating: false, count: 9)) == [])
        #expect(feed(&fewAnswers, [false]) == [2])
        var seventy = AdaptiveController(config: config, levels: 1...5, state: start)
        #expect(feed(&seventy, answers(right: 7, wrong: 3)) == [])
        var sixty = AdaptiveController(config: config, levels: 1...5, state: start)
        #expect(feed(&sixty, answers(right: 6, wrong: 4)) == [2])
    }

    @Test("Running count goes up at 9 of 10 and down below 70 % after 5 checks")
    func runningCountTuning() {
        let config = AdaptiveConfig.standard(for: .runningCount)
        var up = AdaptiveController(config: config, levels: 1...8)
        #expect(feed(&up, answers(right: 9, wrong: 1)) == [2])
        var down = AdaptiveController(config: config, levels: 1...8, state: .init(level: 4))
        #expect(feed(&down, [false, false, false, false]) == [])
        #expect(feed(&down, [false]) == [3])
        var seventy = AdaptiveController(config: config, levels: 1...8, state: .init(level: 4))
        #expect(feed(&seventy, answers(right: 7, wrong: 3).reversed()) == [])
    }

    @Test("Deck countdown goes up after 3 of 3 and down after at most 1 of 3")
    func countdownTuning() {
        let config = AdaptiveConfig.standard(for: .deckCountdown)
        var up = AdaptiveController(config: config, levels: 1...6)
        #expect(feed(&up, [true, true, true]) == [2])
        var stay = AdaptiveController(config: config, levels: 1...6, state: .init(level: 3))
        #expect(feed(&stay, [false, true, true]) == [])
        var down = AdaptiveController(config: config, levels: 1...6, state: .init(level: 3))
        #expect(feed(&down, [true, false, false]) == [2])
    }

    @Test("The window starts again after a change and slides otherwise")
    func windowRestarts() {
        let config = AdaptiveConfig(window: 4, raiseAt: 4, lowerBelow: 0.5, minAnswersToLower: 4)
        var controller = AdaptiveController(config: config, levels: 1...5)
        #expect(feed(&controller, [true, true, true, true]) == [2])
        #expect(controller.state.recent.isEmpty)
        #expect(feed(&controller, [true, true, true, false, true, true, true]) == [])
        #expect(controller.state.recent == [false, true, true, true])
        #expect(feed(&controller, [true]) == [3])
    }

    @Test("The level stays within the ladder")
    func staysOnLadder() {
        let config = AdaptiveConfig(window: 2, raiseAt: 2, lowerBelow: 0.5, minAnswersToLower: 2)
        var top = AdaptiveController(config: config, levels: 1...2, state: .init(level: 2))
        #expect(feed(&top, [true, true, true, true]) == [])
        #expect(top.level == 2)
        var bottom = AdaptiveController(config: config, levels: 1...2)
        #expect(feed(&bottom, [false, false, false]) == [])
        #expect(bottom.level == 1)
    }

    @Test("A stored state is clamped to the ladder and trimmed to the window")
    func storedState() {
        let config = AdaptiveConfig(window: 3, raiseAt: 3, lowerBelow: 0.5, minAnswersToLower: 3)
        let high = AdaptiveController(
            config: config, levels: 1...4, state: .init(level: 9, recent: [false, true, true, true, false]))
        #expect(high.state == .init(level: 4, recent: [true, true, false]))
        #expect(AdaptiveController(config: config, levels: 2...4, state: .init(level: 0)).level == 2)
        #expect(AdaptiveController(config: config, levels: 2...4).level == 2)
    }

    @Test("Controller state and config round-trip through JSON")
    func roundTrip() throws {
        let state = AdaptiveController.State(level: 3, recent: [true, false, true])
        #expect(try JSONDecoder().decode(AdaptiveController.State.self, from: JSONEncoder().encode(state)) == state)
        let config = AdaptiveConfig.standard(for: .runningCount)
        #expect(try JSONDecoder().decode(AdaptiveConfig.self, from: JSONEncoder().encode(config)) == config)
    }
}
