import BlackjackCore
import Foundation

/// A drill: produces the steps of a practice (cards to show, questions to ask) and evaluates answers.
///
/// A drill never decides by itself what is right: cards, counts and correct answers come from BlackjackCore (D4).
/// Questions, answers and feedback are structured values, not text; the app turns them into words through the
/// String Catalog. A ``TrainingSession`` runs a drill, measures the time and applies adaptive difficulty.
public protocol Drill: Sendable {
    associatedtype Question: Hashable, Sendable
    associatedtype Answer: Hashable, Sendable
    associatedtype Feedback: Hashable, Sendable

    var kind: DrillKind { get }
    /// Number of difficulty levels; levels are numbered from 1 (P1 in the docs) to `levelCount`.
    var levelCount: Int { get }
    /// The current level. The session sets it from the adaptive controller; steps produced after a change use it.
    var level: Int { get set }

    /// The next step, or `nil` when the drill has nothing more to show (a deck countdown after its deck).
    mutating func nextStep() -> DrillStep<Question>?

    /// Whether an answer is right, and what to show about it. `nil` means no answer was given in time.
    ///
    /// Must not change the drill: a right answer given too late still counts as wrong, and the session reports the
    /// final verdict through ``answered(_:correct:at:)``.
    func evaluate(_ answer: Answer?, to question: Question) -> DrillEvaluation<Feedback>

    /// Called once per question with the final verdict, so the drill can schedule what comes back.
    mutating func answered(_ question: Question, correct: Bool, at date: Date)

    /// Called once per question with the final verdict and the answer given (`nil` when none came), for a drill
    /// whose next question builds on the user's answer. By default it calls ``answered(_:correct:at:)``.
    mutating func answered(_ question: Question, answer: Answer?, correct: Bool, at date: Date)
}

extension Drill {
    /// Every level of the drill's ladder.
    public var levels: ClosedRange<Int> { 1...levelCount }

    public mutating func answered(_ question: Question, correct: Bool, at date: Date) {}

    public mutating func answered(_ question: Question, answer: Answer?, correct: Bool, at date: Date) {
        answered(question, correct: correct, at: date)
    }
}

/// What a drill wants to happen next.
public enum DrillStep<Question: Hashable & Sendable>: Hashable, Sendable {
    /// Show cards, all at once. With a duration the presenter moves on by itself after it; without one the user
    /// moves on (flips the next card).
    case show([Card], duration: Duration?)
    /// Show the table as a player there sees it (D22). With a duration the presenter moves on by itself after it;
    /// without one the user moves on.
    case table(TableSnapshot, duration: Duration?)
    /// The shoe was shuffled: the running count starts again from the system's initial count.
    case shuffle
    /// Ask a question.
    case ask(DrillPrompt<Question>)
}

/// A question with what the engine needs to run and record it.
public struct DrillPrompt<Question: Hashable & Sendable>: Hashable, Sendable {
    public var question: Question
    /// The item this question trains, for mastery and statistics, e.g. a ``StrategySituation/id``.
    public var item: String
    /// The time allowed, or `nil` for no limit.
    public var timeLimit: TimeLimit?

    public init(_ question: Question, item: String, timeLimit: TimeLimit? = nil) {
        self.question = question
        self.item = item
        self.timeLimit = timeLimit
    }
}

/// How long the user has for an answer. An answer after the limit counts as wrong, like no answer (D18 A3).
public struct TimeLimit: Hashable, Sendable, Codable {
    /// Where the time is measured from.
    public enum Start: String, Hashable, Sendable, Codable {
        /// From the moment the question is asked.
        case question
        /// From the first card shown after the previous question timed this way (or after the session start).
        /// Time spent on other questions in between does not count: checks pause the clock.
        case firstCard
    }

    public var duration: Duration
    public var start: Start

    public init(_ duration: Duration, from start: Start = .question) {
        self.duration = duration
        self.start = start
    }
}

/// A drill's verdict on one answer.
public struct DrillEvaluation<Feedback: Hashable & Sendable>: Hashable, Sendable {
    public var correct: Bool
    public var feedback: Feedback

    public init(correct: Bool, feedback: Feedback) {
        self.correct = correct
        self.feedback = feedback
    }
}
