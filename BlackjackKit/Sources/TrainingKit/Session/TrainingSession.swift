import BlackjackCore
import Foundation

/// Runs a drill and reports what happens as a stream of events, for the visual UI and later the voice bridge.
///
/// The presenter drives the pace: ``start()`` emits the first step; after showing cards for their duration (or
/// when the user flips the next card), after a shuffle notice and after the feedback for an answer it calls
/// ``advance()``. Answers go to ``submit(_:)``; when the presenter's timer runs out it submits `nil`. The session
/// measures every answer with its injected clock, so an answer that arrives after the limit counts as wrong even if
/// the timer was late (D18 A3). ``pause()`` stops that clock until ``resume()``. After each answer the adaptive
/// controller may change the drill's level.
///
/// Calls that do not fit the current step (a second answer, an `advance()` while a question waits) are ignored
/// and return `false`, so a timer firing just as the user answers is harmless.
public actor TrainingSession<D: Drill> {
    public enum Event: Hashable, Sendable {
        case showCards([Card], duration: Duration?)
        /// The table changed: a card dealt, a play made, a round settled.
        case showTable(TableSnapshot, duration: Duration?)
        /// The shoe was shuffled; the running count starts again.
        case shuffled
        case askQuestion(DrillPrompt<D.Question>)
        case answerEvaluated(AnswerResult<D.Feedback>)
        /// The adaptive controller moved the level; comes right after the answer that caused it.
        case difficultyChanged(from: Int, to: Int)
        /// The last event: the session ended, by itself or through ``end()``.
        case finished(SessionSummary)
    }

    private enum Phase {
        case ready
        case showing
        case asking(DrillPrompt<D.Question>, askedAt: Duration)
        case answered
        case finished
    }

    public nonisolated let events: AsyncStream<Event>
    private let continuation: AsyncStream<Event>.Continuation
    private var drill: D
    private var adaptive: AdaptiveController?
    private let questionLimit: Int?
    private let revealsAnswers: Bool
    private let clock: TrainingClock
    private let startLevel: Int
    private var records: [AnswerRecord] = []
    private var phase = Phase.ready

    /// Start of the run a ``TimeLimit/Start/firstCard`` question measures, and the time paused for other questions.
    private var runStart: Duration?
    private var pausedInRun = Duration.zero
    private var pauseStart: Duration?
    /// Time spent paused through ``pause()``, left out of every answer time.
    private var pausedTotal = Duration.zero
    private var pausedAt: Duration?

    /// - Parameters:
    ///   - adaptive: Moves the level after each answer; its level replaces the drill's. Its levels must be the
    ///     drill's ``Drill/levels``. `nil` keeps the level fixed (an exam).
    ///   - questionLimit: The session ends after this many answers; `nil` runs until the drill has no more steps
    ///     or ``end()`` is called.
    ///   - revealsAnswers: `false` leaves the feedback out of ``Event/answerEvaluated(_:)`` (an exam).
    public init(
        drill: D,
        adaptive: AdaptiveController? = nil,
        questionLimit: Int? = nil,
        revealsAnswers: Bool = true,
        clock: TrainingClock = .live
    ) {
        var drill = drill
        if let adaptive { drill.level = adaptive.level }
        self.drill = drill
        self.adaptive = adaptive
        self.questionLimit = questionLimit
        self.revealsAnswers = revealsAnswers
        self.clock = clock
        self.startLevel = drill.level
        (events, continuation) = AsyncStream.makeStream(of: Event.self)
    }

    deinit {
        continuation.finish()
    }

    /// Emits the first step. Returns `false` if the session has already started.
    @discardableResult
    public func start() -> Bool {
        guard case .ready = phase else { return false }
        emitNextStep()
        return true
    }

    /// Moves on after shown cards, a shuffle notice or an answer's feedback.
    @discardableResult
    public func advance() -> Bool {
        guard !isPaused else { return false }
        switch phase {
        case .showing, .answered:
            emitNextStep()
            return true
        case .ready, .asking, .finished:
            return false
        }
    }

    /// Whether the session is paused; answers and moving on are ignored until ``resume()``.
    public var isPaused: Bool { pausedAt != nil }

    /// Stops the clock: time until ``resume()`` does not count towards any answer time. Returns `false` if the
    /// session is already paused or finished.
    @discardableResult
    public func pause() -> Bool {
        if case .finished = phase { return false }
        guard pausedAt == nil else { return false }
        pausedAt = clock.elapsed()
        return true
    }

    /// Starts the clock again after ``pause()``.
    @discardableResult
    public func resume() -> Bool {
        guard let pausedAt else { return false }
        pausedTotal += clock.elapsed() - pausedAt
        self.pausedAt = nil
        return true
    }

    /// The clock's time without the pauses: what answer times are measured in.
    private func activeElapsed() -> Duration {
        clock.elapsed() - pausedTotal
    }

    /// Answers the waiting question; `nil` when its time ran out without an answer.
    @discardableResult
    public func submit(_ answer: D.Answer?) -> Bool {
        guard !isPaused, case .asking(let prompt, let askedAt) = phase else { return false }
        let now = activeElapsed()
        let responseTime: Duration
        if prompt.timeLimit?.start == .firstCard {
            responseTime = now - (runStart ?? askedAt) - pausedInRun
            runStart = nil
            pausedInRun = .zero
        } else {
            responseTime = now - askedAt
        }
        let late = prompt.timeLimit.map { responseTime > $0.duration } ?? false
        let timedOut = answer == nil || late
        let evaluation = drill.evaluate(answer, to: prompt.question)
        let correct = evaluation.correct && !timedOut
        let date = clock.date()
        let record = AnswerRecord(
            drill: drill.kind,
            item: prompt.item,
            correct: correct,
            timedOut: timedOut,
            responseTime: responseTime,
            level: drill.level,
            date: date
        )
        records.append(record)
        drill.answered(prompt.question, answer: answer, correct: correct, at: date)
        phase = .answered
        let result = AnswerResult(record: record, feedback: revealsAnswers ? evaluation.feedback : nil)
        continuation.yield(.answerEvaluated(result))
        if let newLevel = adaptive?.record(correct: correct) {
            let oldLevel = drill.level
            drill.level = newLevel
            continuation.yield(.difficultyChanged(from: oldLevel, to: newLevel))
        }
        return true
    }

    /// Ends the session now; a waiting question is dropped without a record.
    @discardableResult
    public func end() -> Bool {
        if case .finished = phase { return false }
        finish(endedEarly: !limitReached)
        return true
    }

    private var limitReached: Bool {
        questionLimit.map { records.count >= $0 } ?? false
    }

    private func emitNextStep() {
        let now = activeElapsed()
        if let pauseStart {
            pausedInRun += now - pauseStart
            self.pauseStart = nil
        }
        guard !limitReached, let step = drill.nextStep() else {
            finish(endedEarly: false)
            return
        }
        switch step {
        case .show(let cards, let duration):
            if runStart == nil { runStart = now }
            phase = .showing
            continuation.yield(.showCards(cards, duration: duration))
        case .table(let snapshot, let duration):
            if runStart == nil { runStart = now }
            phase = .showing
            continuation.yield(.showTable(snapshot, duration: duration))
        case .shuffle:
            phase = .showing
            continuation.yield(.shuffled)
        case .ask(let prompt):
            if runStart != nil, prompt.timeLimit?.start != .firstCard { pauseStart = now }
            phase = .asking(prompt, askedAt: now)
            continuation.yield(.askQuestion(prompt))
        }
    }

    private func finish(endedEarly: Bool) {
        phase = .finished
        let summary = SessionSummary(
            drill: drill.kind,
            records: records,
            startLevel: startLevel,
            endLevel: drill.level,
            adaptiveState: adaptive?.state,
            endedEarly: endedEarly
        )
        continuation.yield(.finished(summary))
        continuation.finish()
    }
}

/// The result of one answer as the presenter sees it.
public struct AnswerResult<Feedback: Hashable & Sendable>: Hashable, Sendable {
    public var record: AnswerRecord
    /// What to show about the answer; `nil` when the session does not reveal answers (an exam).
    public var feedback: Feedback?

    public init(record: AnswerRecord, feedback: Feedback?) {
        self.record = record
        self.feedback = feedback
    }
}
