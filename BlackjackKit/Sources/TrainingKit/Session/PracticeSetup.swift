import Foundation

/// How the user wants to practise a drill: the level, and for flashcards which hands.
///
/// An adaptive session starts at the stored level and stores its state at the end, so the level carries over
/// (D18 A4). A fixed level session records its answers (mastery, statistics) but leaves the adaptive state and the
/// highest level alone: ``SessionSummary/adaptiveState`` is `nil` for it.
public struct PracticeSetup: Hashable, Sendable, Codable {
    public enum Level: Hashable, Sendable, Codable {
        case adaptive
        case fixed(Int)
    }

    public var drill: DrillKind
    public var level: Level
    /// Flashcard categories to ask; `nil` lets them join as the previous one is mastered (D18 C1). Other drills
    /// ignore it.
    public var categories: Set<StrategySituation.Category>?

    public init(drill: DrillKind, level: Level = .adaptive, categories: Set<StrategySituation.Category>? = nil) {
        self.drill = drill
        self.level = level
        self.categories = categories
    }

    public var isAdaptive: Bool { level == .adaptive }

    /// The flashcard selection for these settings. An empty set of categories means every category.
    public var flashcardSelection: StrategyFlashcardsDrill.Selection {
        guard let categories else { return .progressive }
        return .categories(categories.isEmpty ? Set(StrategySituation.Category.allCases) : categories)
    }

    /// The level the session starts at: the stored adaptive level (the first one before any session), or the
    /// fixed level, kept on the drill's ladder.
    public func startLevel(stored: AdaptiveController.State?) -> Int {
        let levels = 1...drill.levelCount
        switch level {
        case .adaptive: return (stored?.level ?? levels.lowerBound).clamped(to: levels)
        case .fixed(let level): return level.clamped(to: levels)
        }
    }

    /// A practice session of `drill`: the drill's number of questions, with the adaptive controller resumed from
    /// `stored` or the level fixed.
    public func session<D: Drill>(
        _ drill: D,
        stored: AdaptiveController.State?,
        clock: TrainingClock = .live
    ) -> TrainingSession<D> {
        precondition(drill.kind == self.drill, "The setup is for another drill")
        var drill = drill
        let adaptive: AdaptiveController?
        switch level {
        case .adaptive:
            adaptive = AdaptiveController(config: .standard(for: drill.kind), levels: drill.levels, state: stored)
        case .fixed:
            adaptive = nil
            drill.level = startLevel(stored: stored)
        }
        return TrainingSession(
            drill: drill,
            adaptive: adaptive,
            questionLimit: drill.kind.questionsPerSession,
            clock: clock
        )
    }
}
