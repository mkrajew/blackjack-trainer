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

/// A balanced test system with half-point tags; never shipped.
let halvesSystem = try! CountingSystem(
    jsonData: Data(
        #"""
        {
          "id": "halves-fixture", "name": "Half-point fixture", "reference": { "source": "Test fixture only" },
          "balanced": true, "usesTrueCount": true,
          "tags": { "2": 0.5, "3": 1, "4": 1, "5": 1.5, "6": 1, "7": 0.5, "8": 0, "9": -0.5,
                    "T": -1, "J": -1, "Q": -1, "K": -1, "A": -1 }
        }
        """#.utf8
    )
)

/// A complete chart for tests: hit on every hard total, stand on every soft total, split every pair, with the given
/// cells replaced, e.g. `["soft 18 vs T": "Rs"]`.
func testChart(_ overrides: [String: String] = [:]) throws -> StrategyChart {
    let columns = ["2", "3", "4", "5", "6", "7", "8", "9", "T", "A"]
    func row(_ name: String, _ code: String) -> [String] {
        columns.map { overrides["\(name) vs \($0)"] ?? code }
    }
    let chart: [String: Any] = [
        "id": "test",
        "name": "Test chart",
        "rules": ["test"],
        "reference": ["source": "Test"],
        "dealer": columns,
        "hard": Dictionary(uniqueKeysWithValues: (4...21).map { ("\($0)", row("hard \($0)", "H")) }),
        "soft": Dictionary(uniqueKeysWithValues: (12...21).map { ("\($0)", row("soft \($0)", "S")) }),
        "pairs": Dictionary(uniqueKeysWithValues: columns.map { ($0, row("pair \($0)", "P")) }),
    ]
    return try StrategyChart(jsonData: JSONSerialization.data(withJSONObject: chart))
}

/// Answers every question of a session with `answer` and returns the summary.
func runSession<D: Drill>(
    _ session: TrainingSession<D>,
    answer: (DrillPrompt<D.Question>) -> D.Answer?
) async -> SessionSummary? {
    await session.start()
    for await event in session.events {
        switch event {
        case .askQuestion(let prompt): await session.submit(answer(prompt))
        case .finished(let summary): return summary
        case .difficultyChanged: break
        default: await session.advance()
        }
    }
    return nil
}
