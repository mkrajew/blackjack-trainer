import Foundation

/// The session's source of time: a monotonic clock for answer times and the wall clock for record dates.
///
/// Injected so tests (and a replay) control time exactly.
public struct TrainingClock: Sendable {
    /// Time since some fixed origin; only differences are used.
    public var elapsed: @Sendable () -> Duration
    /// The current date, stored in records and used for spaced repetition.
    public var date: @Sendable () -> Date

    public init(elapsed: @escaping @Sendable () -> Duration, date: @escaping @Sendable () -> Date) {
        self.elapsed = elapsed
        self.date = date
    }

    /// The real clocks: `ContinuousClock` and `Date()`.
    public static var live: TrainingClock {
        let clock = ContinuousClock()
        let origin = clock.now
        return TrainingClock(elapsed: { origin.duration(to: clock.now) }, date: { Date() })
    }
}
