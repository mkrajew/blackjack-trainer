/// The drills of the chapters. Records, adaptive settings and mastery are kept per kind.
public enum DrillKind: String, CaseIterable, Codable, CodingKeyRepresentable, Hashable, Sendable {
    /// Multiple choice questions about the rules: totals, soft or hard, blackjack, bust, who wins, the dealer.
    case rulesQuiz
    /// A two-card hand against a dealer up card; the answer is the basic strategy play.
    case strategyFlashcards
    /// One card at a time; the answer is its tag in the counting system.
    case hiLoValues
    /// Cards from a shoe at a set pace; the answer is the running count at a check.
    case runningCount
    /// One deck flipped by the user; the answer comes at the end, against the clock.
    case deckCountdown
    /// A hand, a dealer up card and a true count; the answer is the play with deviations, or insurance.
    case deviations

    /// Levels in the drill's ladder.
    public var levelCount: Int {
        switch self {
        case .rulesQuiz: RulesQuizDrill.ladder.count
        case .strategyFlashcards: StrategyFlashcardsDrill.ladder.count
        case .hiLoValues: CardValuesDrill.ladder.count
        case .runningCount: RunningCountDrill.ladder.count
        case .deckCountdown: DeckCountdownDrill.ladder.count
        case .deviations: DeviationsDrill.ladder.count
        }
    }

    /// Questions in one practice session (D18): a deck countdown is one deck, so one question.
    public var questionsPerSession: Int {
        switch self {
        case .strategyFlashcards, .hiLoValues, .deviations: 20
        case .rulesQuiz, .runningCount: 10
        case .deckCountdown: 1
        }
    }
}
