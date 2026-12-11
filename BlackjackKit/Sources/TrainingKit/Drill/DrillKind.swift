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
    /// The discard tray; the answer is decks remaining in half-deck steps.
    case decksRemaining
    /// A running count and decks remaining; the answer is the true count.
    case trueCount
    /// A true count; the answer is the bet from the bet ramp.
    case betting
    /// A round of cards, then running count, decks remaining, true count and bet.
    case countToBet
    /// A hand, a dealer up card and a true count; the answer is the play with deviations, or insurance.
    case deviations
    /// A casino table: bets, plays, insurance and count checks while the dealer and virtual players play.
    case casinoTable

    /// Levels in the drill's ladder.
    public var levelCount: Int {
        switch self {
        case .rulesQuiz: RulesQuizDrill.ladder.count
        case .strategyFlashcards: StrategyFlashcardsDrill.ladder.count
        case .hiLoValues: CardValuesDrill.ladder.count
        case .runningCount: RunningCountDrill.ladder.count
        case .deckCountdown: DeckCountdownDrill.ladder.count
        case .decksRemaining: DecksRemainingDrill.ladder.count
        case .trueCount: TrueCountDrill.ladder.count
        case .betting: BettingDrill.ladder.count
        case .countToBet: CountToBetDrill.ladder.count
        case .deviations: DeviationsDrill.ladder.count
        case .casinoTable: CasinoTableDrill.ladder.count
        }
    }

    /// Questions in one practice session (D18 D1, D20 B): a deck countdown is one deck, so one question; count to
    /// bet is 5 rounds of 4 answers. `nil` for the casino table, which ends after its rounds (D22 C1) whatever the
    /// number of answers.
    public var questionsPerSession: Int? {
        switch self {
        case .casinoTable: nil
        case .strategyFlashcards, .hiLoValues, .deviations: 20
        case .rulesQuiz, .runningCount: 10
        case .deckCountdown: 1
        case .decksRemaining, .trueCount, .betting: 15
        case .countToBet: 20
        }
    }
}
