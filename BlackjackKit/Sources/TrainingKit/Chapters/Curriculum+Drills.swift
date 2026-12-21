extension Curriculum {
    /// The chapter a drill belongs to.
    public func chapter(of drill: DrillKind) -> Chapter? {
        chapters.first { $0.drills.contains(drill) }
    }

    /// Whether a milestone is about a drill: a level of that drill, or strategy mastery for flashcards.
    public static func milestone(_ milestone: Milestone, concerns drill: DrillKind) -> Bool {
        switch milestone.criterion {
        case .mastery: drill == .strategyFlashcards
        case .deviationMastery: drill == .deviations
        case .level(let kind, _): kind == drill
        }
    }

    /// How far the user is towards a milestone, from 0 to 1: the mastered share against the required share, or the
    /// highest level against the required level.
    public func share(
        of milestone: Milestone,
        progress: LearnerProgress,
        situations: [StrategySituation],
        deviations: [DeviationSituation] = Curriculum.standardDeviations
    ) -> Double {
        switch milestone.criterion {
        case .deviationMastery(let group, let share):
            let ids = deviations.filter { $0.group == group }.map(\.id)
            guard share > 0, !ids.isEmpty else { return 1 }
            return min(progress.mastery.masteredShare(of: ids) / share, 1)
        case .mastery(let category, let share):
            let ids = situations.filter { $0.category == category }.map(\.id)
            guard share > 0 else { return 1 }
            return min(progress.mastery.masteredShare(of: ids) / share, 1)
        case .level(let drill, let level):
            guard level > 0 else { return 1 }
            return min(Double(progress.highestLevels[drill, default: 0]) / Double(level), 1)
        }
    }

    /// The milestone a drill works towards now: the first one of its chapter that concerns the drill and is not
    /// reached, or `nil` when all of them are.
    public func nextMilestone(
        for drill: DrillKind,
        progress: LearnerProgress,
        situations: [StrategySituation],
        deviations: [DeviationSituation] = Curriculum.standardDeviations
    ) -> Milestone? {
        chapter(of: drill)?.milestones.first {
            Self.milestone($0, concerns: drill)
                && !isReached($0, progress: progress, situations: situations, deviations: deviations)
        }
    }

    /// Chapters whose drills the user may practise: available and unlocked.
    public func practiceChapters(progress: LearnerProgress) -> [Chapter] {
        chapters.filter { $0.isAvailable && !$0.isIntroduction && isUnlocked($0, progress: progress) }
    }
}

extension SessionSummary {
    /// The longest run of right answers in a row.
    public var bestStreak: Int {
        var best = 0
        var current = 0
        for record in records {
            current = record.correct ? current + 1 : 0
            best = max(best, current)
        }
        return best
    }
}
