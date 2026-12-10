import BlackjackCore
import Foundation
import Synchronization
import TrainingKit

/// A clock the test moves by hand. Dates follow the elapsed time from a fixed start.
final class ManualClock: Sendable {
    static let startDate = Date(timeIntervalSince1970: 1_800_000_000)
    private let now = Mutex(Duration.zero)

    func advance(by duration: Duration) {
        now.withLock { $0 += duration }
    }

    var clock: TrainingClock {
        TrainingClock(
            elapsed: { self.now.withLock { $0 } },
            date: { Self.startDate.addingTimeInterval(self.now.withLock { $0 }.seconds) }
        )
    }
}

extension Duration {
    var seconds: TimeInterval {
        Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}

/// Every final verdict a drill received.
final class VerdictLog: Sendable {
    struct Verdict: Hashable {
        var question: Int
        var correct: Bool
        var date: Date
    }

    private let verdicts = Mutex<[Verdict]>([])

    func append(_ verdict: Verdict) {
        verdicts.withLock { $0.append(verdict) }
    }

    var all: [Verdict] { verdicts.withLock { $0 } }
}

/// Plays a fixed list of steps. The right answer to a question is the question itself; the feedback is the right
/// answer.
struct ScriptedDrill: Drill {
    var kind = DrillKind.hiLoValues
    var levelCount = 3
    var level = 1
    var steps: [DrillStep<Int>]
    var log: VerdictLog?

    mutating func nextStep() -> DrillStep<Int>? {
        steps.isEmpty ? nil : steps.removeFirst()
    }

    func evaluate(_ answer: Int?, to question: Int) -> DrillEvaluation<Int> {
        DrillEvaluation(correct: answer == question, feedback: question)
    }

    mutating func answered(_ question: Int, correct: Bool, at date: Date) {
        log?.append(.init(question: question, correct: correct, date: date))
    }
}

/// Asks its level forever, so a test sees when the level changes. Keeps the default `answered`.
struct LevelDrill: Drill {
    let kind = DrillKind.strategyFlashcards
    let levelCount = 3
    var level = 1

    mutating func nextStep() -> DrillStep<Int>? {
        .ask(DrillPrompt(level, item: "level-\(level)"))
    }

    func evaluate(_ answer: Int?, to question: Int) -> DrillEvaluation<Int> {
        DrillEvaluation(correct: answer == question, feedback: question)
    }
}

func card(_ code: String) -> Card {
    Card(code: code)!
}
