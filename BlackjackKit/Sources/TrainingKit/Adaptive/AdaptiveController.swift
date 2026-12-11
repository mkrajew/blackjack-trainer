/// When the adaptive controller raises or lowers a drill's level. All thresholds of one drill in one place (D18 A1).
public struct AdaptiveConfig: Hashable, Sendable, Codable {
    /// How many recent answers are looked at.
    public var window: Int
    /// Right answers needed in a full window to go one level up.
    public var raiseAt: Int
    /// Go one level down when the share of right answers in the window falls below this…
    public var lowerBelow: Double
    /// …once the window holds at least this many answers.
    public var minAnswersToLower: Int

    public init(window: Int, raiseAt: Int, lowerBelow: Double, minAnswersToLower: Int) {
        self.window = window
        self.raiseAt = raiseAt
        self.lowerBelow = lowerBelow
        self.minAnswersToLower = minAnswersToLower
    }

    /// The tuning of D18 A1, D20 B and D22 C1.
    public static func standard(for kind: DrillKind) -> AdaptiveConfig {
        switch kind {
        case .rulesQuiz, .strategyFlashcards, .hiLoValues, .deviations, .casinoTable:
            AdaptiveConfig(window: 20, raiseAt: 18, lowerBelow: 0.7, minAnswersToLower: 10)
        case .runningCount:
            AdaptiveConfig(window: 10, raiseAt: 9, lowerBelow: 0.7, minAnswersToLower: 5)
        case .deckCountdown:
            // Three decks: up after 3 of 3, down after at most 1 of 3.
            AdaptiveConfig(window: 3, raiseAt: 3, lowerBelow: 0.5, minAnswersToLower: 3)
        case .decksRemaining, .trueCount, .betting:
            AdaptiveConfig(window: 10, raiseAt: 9, lowerBelow: 0.7, minAnswersToLower: 5)
        case .countToBet:
            // Three rounds of four answers.
            AdaptiveConfig(window: 12, raiseAt: 11, lowerBelow: 0.7, minAnswersToLower: 8)
        }
    }
}

/// Moves a drill's level from the user's recent answers.
///
/// The window slides over the last ``AdaptiveConfig/window`` answers and starts empty after every level change
/// (D18 A2). The level never leaves the drill's ladder. ``state`` is what the app stores, so the level and the
/// window carry over to the next session (D18 A4).
public struct AdaptiveController: Hashable, Sendable {
    public struct State: Hashable, Sendable, Codable {
        public var level: Int
        /// Recent answers, oldest first: `true` for right.
        public var recent: [Bool]

        public init(level: Int, recent: [Bool] = []) {
            self.level = level
            self.recent = recent
        }
    }

    public let config: AdaptiveConfig
    public let levels: ClosedRange<Int>
    public private(set) var state: State

    public var level: Int { state.level }

    /// A controller for a drill's ladder. A stored state is clamped to the ladder and trimmed to the window, so it
    /// survives a change of either; without one the drill starts at its first level.
    public init(config: AdaptiveConfig, levels: ClosedRange<Int>, state: State? = nil) {
        self.config = config
        self.levels = levels
        var state = state ?? State(level: levels.lowerBound)
        state.level = state.level.clamped(to: levels)
        state.recent = Array(state.recent.suffix(config.window))
        self.state = state
    }

    /// Adds an answer; returns the new level if it changed.
    @discardableResult
    public mutating func record(correct: Bool) -> Int? {
        state.recent.append(correct)
        if state.recent.count > config.window { state.recent.removeFirst() }
        let right = state.recent.count { $0 }
        if state.recent.count == config.window, right >= config.raiseAt, level < levels.upperBound {
            return change(to: level + 1)
        }
        if state.recent.count >= config.minAnswersToLower,
            // Division, not multiplication: 7 / 10 rounds to the same double as the literal 0.7, so 70 % is not
            // "below 70 %".
            Double(right) / Double(state.recent.count) < config.lowerBelow,
            level > levels.lowerBound
        {
            return change(to: level - 1)
        }
        return nil
    }

    private mutating func change(to newLevel: Int) -> Int {
        state = State(level: newLevel)
        return newLevel
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
