import BlackjackCore
import Foundation
import Observation

/// Presents a ``TrainingSession`` to a screen: turns its events into state and keeps the pace.
///
/// The runner shows cards for their duration, a shuffle notice for a moment, and moves on by itself after a right
/// answer; after a wrong one it waits for ``continue()``. It runs the answer timer and submits no answer when it
/// runs out. ``togglePause()`` stops the session's clock, the timer and any pending step together. The screen
/// calls ``run()`` once (from `.task`) and reads ``phase``; the counters are triggers for haptics and animations.
///
/// Everything the screen shows comes from the session's events: the runner never decides what is right (D4).
@MainActor
@Observable
public final class DrillRunner<D: Drill> {
    public enum Phase: Equatable {
        /// Before the first event.
        case starting
        /// Cards to show. `duration` `nil` means the user flips the next card (``flip()``).
        case showing([Card], duration: Duration?)
        /// The table as a player there sees it. `duration` `nil` means the user moves on (``flip()``).
        case table(TableSnapshot, duration: Duration?)
        /// The shoe was shuffled; the count starts again.
        case shuffled
        case asking(DrillPrompt<D.Question>)
        case answered(Answered)
        case finished(SessionSummary)
    }

    /// A question with the user's answer and the session's verdict.
    public struct Answered: Equatable {
        public var prompt: DrillPrompt<D.Question>
        /// `nil` when the time ran out.
        public var answer: D.Answer?
        public var result: AnswerResult<D.Feedback>

        public var correct: Bool { result.record.correct }
        public var timedOut: Bool { result.record.timedOut }

        public init(prompt: DrillPrompt<D.Question>, answer: D.Answer?, result: AnswerResult<D.Feedback>) {
            self.prompt = prompt
            self.answer = answer
            self.result = result
        }
    }

    /// The answer timer: how much time is left, and since when it runs (`nil` while stopped).
    public struct Countdown: Equatable, Sendable {
        public var total: Duration
        public var remaining: Duration
        public var runningSince: Date?

        public init(total: Duration, remaining: Duration, runningSince: Date?) {
            self.total = total
            self.remaining = remaining
            self.runningSince = runningSince
        }

        public func remaining(at date: Date) -> Duration {
            guard let runningSince else { return remaining }
            return max(remaining - .seconds(date.timeIntervalSince(runningSince)), .zero)
        }

        /// The share of the time left, from 1 to 0, for the timer bar.
        public func fraction(at date: Date) -> Double {
            guard total > .zero else { return 0 }
            return remaining(at: date) / total
        }

        mutating func stop(at date: Date) {
            remaining = remaining(at: date)
            runningSince = nil
        }

        mutating func start(at date: Date) {
            if runningSince == nil { runningSince = date }
        }
    }

    /// How long the runner waits by itself.
    public struct Pace: Hashable, Sendable {
        /// After a right answer, before the next step; `nil` waits for ``continue()`` as after a wrong answer.
        public var afterCorrect: Duration?
        /// After an answer in a session that reveals nothing (an exam).
        public var afterHiddenAnswer: Duration
        /// How long the shuffle notice stays.
        public var shuffleNotice: Duration

        public init(
            afterCorrect: Duration? = .milliseconds(700),
            afterHiddenAnswer: Duration = .milliseconds(300),
            shuffleNotice: Duration = .seconds(2)
        ) {
            self.afterCorrect = afterCorrect
            self.afterHiddenAnswer = afterHiddenAnswer
            self.shuffleNotice = shuffleNotice
        }
    }

    public private(set) var phase = Phase.starting
    public private(set) var isPaused = false
    /// The answer timer, `nil` while no time limit applies.
    public private(set) var countdown: Countdown?
    /// The level questions are asked at now.
    public private(set) var level: Int
    /// Every answer so far, in order: what the summary lists as mistakes.
    public private(set) var history: [Answered] = []
    /// Cards shown so far.
    public private(set) var cardsShown = 0
    /// Steps of cards shown so far: changes with every new card or group.
    public private(set) var showCount = 0
    public private(set) var correctCount = 0
    public private(set) var wrongCount = 0
    /// Answers whose time ran out.
    public private(set) var timeoutCount = 0
    /// Questions asked so far.
    public private(set) var questionCount = 0
    /// The last level change, from the adaptive controller.
    public private(set) var levelChange: (from: Int, to: Int)?

    public let questionLimit: Int?
    public let pace: Pace
    /// The time limit of a ``TimeLimit/Start/firstCard`` question, to run the timer from the first card before
    /// the question is asked (the deck countdown).
    public let runTimeLimit: Duration?

    private let session: TrainingSession<D>
    private let now: @Sendable () -> Date
    private let sleep: @Sendable (Duration) async throws -> Void
    private var hasRun = false
    private var isSubmitting = false
    private var pendingAnswer: D.Answer?
    private var askedPrompt: DrillPrompt<D.Question>?
    /// A step the runner takes by itself after a delay, kept so a pause can stop and resume it.
    private var scheduled: (action: Action, remaining: Duration, since: Date)?
    private var scheduledTask: Task<Void, Never>?

    private enum Action {
        case advance
        case timeout
    }

    /// - Parameters:
    ///   - level: The level the session starts at, for the screen's subtitle before the first change.
    ///   - questionLimit: The session's number of questions, for "3 of 10".
    ///   - runTimeLimit: See ``runTimeLimit``.
    ///   - now: The wall clock for the timer bar.
    ///   - sleep: Waits; tests pass one that returns at once.
    public init(
        session: TrainingSession<D>,
        level: Int,
        questionLimit: Int?,
        pace: Pace = Pace(),
        runTimeLimit: Duration? = nil,
        now: @escaping @Sendable () -> Date = { Date() },
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.session = session
        self.level = level
        self.questionLimit = questionLimit
        self.pace = pace
        self.runTimeLimit = runTimeLimit
        self.now = now
        self.sleep = sleep
    }

    /// The summary once the session has finished.
    public var summary: SessionSummary? {
        if case .finished(let summary) = phase { summary } else { nil }
    }

    /// Starts the session and follows its events until it finishes. Call once; returns when the session ends.
    public func run() async {
        guard !hasRun else { return }
        hasRun = true
        let events = session.events
        await session.start()
        for await event in events {
            handle(event)
        }
    }

    /// Answers the waiting question. Ignored while paused, after the time ran out or after a first answer.
    public func answer(_ answer: D.Answer) {
        guard !isPaused, !isSubmitting, case .asking = phase else { return }
        submit(answer)
    }

    /// Moves on after a wrong answer's feedback or a shuffle notice.
    public func `continue`() {
        guard !isPaused else { return }
        switch phase {
        case .answered, .shuffled: advance()
        default: break
        }
    }

    /// Shows the next card when the user sets the pace.
    public func flip() {
        guard !isPaused else { return }
        switch phase {
        case .showing(_, duration: nil), .table(_, duration: nil): advance()
        default: break
        }
    }

    public func togglePause() {
        guard summary == nil else { return }
        let date = now()
        if isPaused {
            isPaused = false
            Task { await session.resume() }
            if case .asking(let prompt) = phase, prompt.timeLimit == nil {
                // An untimed check keeps the run timer stopped.
            } else {
                countdown?.start(at: date)
            }
            if let scheduled {
                self.scheduled = (scheduled.action, scheduled.remaining, date)
                startScheduledTask()
            }
        } else {
            isPaused = true
            Task { await session.pause() }
            countdown?.stop(at: date)
            if let scheduled {
                scheduledTask?.cancel()
                let elapsed = Duration.seconds(date.timeIntervalSince(scheduled.since))
                self.scheduled = (scheduled.action, max(scheduled.remaining - elapsed, .zero), date)
            }
        }
    }

    /// Ends the session; the summary follows with the answers given so far.
    public func close() {
        cancelScheduled()
        Task {
            await session.resume()
            await session.end()
        }
    }

    // MARK: - Events

    private func handle(_ event: TrainingSession<D>.Event) {
        let date = now()
        switch event {
        case .showCards(let cards, let duration):
            cardsShown += cards.count
            showCount += 1
            phase = .showing(cards, duration: duration)
            if let runTimeLimit, countdown == nil {
                countdown = Countdown(total: runTimeLimit, remaining: runTimeLimit, runningSince: nil)
            }
            if !isPaused { countdown?.start(at: date) }
            if let duration { schedule(.advance, after: duration) }
        case .showTable(let snapshot, let duration):
            cardsShown += snapshot.newCards
            showCount += 1
            phase = .table(snapshot, duration: duration)
            if let duration { schedule(.advance, after: duration) }
        case .shuffled:
            phase = .shuffled
            schedule(.advance, after: pace.shuffleNotice)
        case .askQuestion(let prompt):
            questionCount += 1
            askedPrompt = prompt
            isSubmitting = false
            pendingAnswer = nil
            phase = .asking(prompt)
            switch prompt.timeLimit?.start {
            case .question:
                let limit = prompt.timeLimit!.duration
                countdown = Countdown(total: limit, remaining: limit, runningSince: isPaused ? nil : date)
                schedule(.timeout, after: limit)
            case .firstCard:
                let limit = prompt.timeLimit!.duration
                if countdown == nil {
                    countdown = Countdown(total: limit, remaining: limit, runningSince: isPaused ? nil : date)
                }
                let remaining = countdown!.remaining(at: date)
                if remaining > .zero {
                    schedule(.timeout, after: remaining)
                } else {
                    submit(nil)
                }
            case nil:
                // An untimed check inside a timed run stops the run's timer, as the session's clock does.
                countdown?.stop(at: date)
            }
        case .answerEvaluated(let result):
            cancelScheduled()
            countdown?.stop(at: date)
            guard let prompt = askedPrompt else { return }
            let answered = Answered(prompt: prompt, answer: pendingAnswer, result: result)
            history.append(answered)
            phase = .answered(answered)
            if result.record.correct {
                correctCount += 1
            } else {
                wrongCount += 1
                if result.record.timedOut { timeoutCount += 1 }
            }
            if prompt.timeLimit?.start != .firstCard { countdown = nil }
            if result.feedback == nil {
                schedule(.advance, after: pace.afterHiddenAnswer)
            } else if result.record.correct, let delay = pace.afterCorrect {
                schedule(.advance, after: delay)
            }
        case .difficultyChanged(let from, let to):
            level = to
            levelChange = (from, to)
        case .finished(let summary):
            cancelScheduled()
            countdown?.stop(at: date)
            isPaused = false
            phase = .finished(summary)
        }
    }

    // MARK: - Steps

    private func submit(_ answer: D.Answer?) {
        isSubmitting = true
        pendingAnswer = answer
        cancelScheduled()
        Task { await session.submit(answer) }
    }

    private func advance() {
        cancelScheduled()
        Task { await session.advance() }
    }

    private func schedule(_ action: Action, after delay: Duration) {
        scheduledTask?.cancel()
        scheduled = (action, delay, now())
        if !isPaused { startScheduledTask() }
    }

    private func startScheduledTask() {
        guard let scheduled else { return }
        scheduledTask?.cancel()
        let sleep = sleep
        scheduledTask = Task { [weak self] in
            do {
                try await sleep(scheduled.remaining)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            self?.fire(scheduled.action)
        }
    }

    private func fire(_ action: Action) {
        guard !isPaused else { return }
        scheduled = nil
        scheduledTask = nil
        switch action {
        case .advance:
            switch phase {
            case .showing, .table, .shuffled, .answered: advance()
            default: break
            }
        case .timeout:
            guard !isSubmitting, case .asking = phase else { return }
            submit(nil)
        }
    }

    private func cancelScheduled() {
        scheduledTask?.cancel()
        scheduledTask = nil
        scheduled = nil
    }
}
