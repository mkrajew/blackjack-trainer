import BlackjackCore

/// A guided scenario played at a table: ``TableGame`` deals from a shoe that starts with the scenario's cards, and
/// the coach's note changes as the round goes on.
///
/// Like the table drills it is pulled: call ``next()`` for the next thing to show or ask, answer with
/// ``play(_:)`` or ``resolveInsurance(takes:)``, and start the next round with ``deal()``. Other players follow
/// basic strategy. The table always uses the standard rules, so the lessons and the cards agree.
public struct IntroGame: Sendable {
    public enum Event: Hashable, Sendable {
        /// A card became visible; show the table.
        case frame(TableSnapshot)
        /// The dealer shows an ace and offers insurance.
        case insurance
        /// The player acts. `offered` is what the buttons offer: what the rules allow, narrowed by the scenario.
        case play(TableGame.UserTurn, offered: Set<PlayerAction>)
        /// The round is settled; the snapshot is the final table.
        case roundOver(TableSnapshot)
    }

    public static let rules = RuleSet.standard

    public let scenario: IntroScenario
    /// The round on the table or about to be dealt, from 1.
    public private(set) var round = 1
    /// The coach's note key right now, if there is one.
    public private(set) var note: String?
    /// The round has been dealt and is not settled yet.
    public private(set) var isDealt = false
    /// Units won (positive) or lost across the rounds settled so far, insurance included.
    public private(set) var balance = 0.0
    private var table: TableGame
    private var last: TableSnapshot?
    private var announcedTurn = false
    private var hasActed = false

    /// - Parameter seed: Fills the shoe after the scenario's cards, and everything in a random round.
    public init(scenario: IntroScenario, seed: UInt64) throws {
        self.scenario = scenario
        var generator = SeededGenerator(seed: seed)
        let filler = generator.shuffled(Card.deck + Card.deck + Card.deck)
        let rules = Self.rules
        table = TableGame(
            rules: rules,
            shoe: Shoe(stacked: scenario.cards + filler),
            counter: Counter(system: .hiLo, decks: rules.decks),
            advisor: try StrategyAdvisor(rules: rules, countingSystem: nil)
        )
        note = scenario.note(for: .start)?.text
    }

    public var rounds: Int { scenario.rounds }
    public var isLastRound: Bool { round >= scenario.rounds }

    /// An empty table with the player's spot, before the deal.
    public var emptyTable: TableSnapshot {
        table.emptySnapshot(seats: scenario.seats, userSpot: scenario.userSeat, notice: nil)
    }

    /// Deals the round. The user's bet is the scenario's; every other spot bets one unit.
    public mutating func deal() {
        guard !isDealt else { return }
        table.startRound(spots: scenario.seats, userSpot: scenario.userSeat, userBet: scenario.bet)
        isDealt = true
        announcedTurn = false
        hasActed = false
        if round > 1, scenario.note(for: .start, round: round) == nil { note = nil }
    }

    /// The next card to show, or the question the player must answer, or the end of the round.
    public mutating func next() -> Event? {
        guard isDealt else { return nil }
        switch table.step() {
        case .frame(let frame):
            last = frame.snapshot
            return .frame(frame.snapshot)
        case .userInsurance:
            // Without a note of its own the insurance offer is explained by the app; an old note would be stale.
            note = scenario.note(for: .insurance, round: round)?.text
            return .insurance
        case .userPlay(let turn):
            if !announcedTurn {
                announcedTurn = true
                say(.dealt)
            }
            var offered = turn.allowed
            if let only = scenario.only, !hasActed {
                let narrowed = offered.intersection(only)
                if !narrowed.isEmpty { offered = narrowed }
            }
            return .play(turn, offered: offered)
        case .roundOver:
            isDealt = false
            let outcome = last?.userSeat?.hands.first?.outcome
            say(.settled, outcome: outcome, insured: last?.userSeat?.tookInsurance ?? false)
            if let seat = last?.userSeat { balance += (seat.net ?? 0) + (seat.insuranceNet ?? 0) }
            return .roundOver(last ?? emptyTable)
        }
    }

    public mutating func play(_ action: PlayerAction) {
        table.perform(action, fallback: .stand)
        hasActed = true
        switch action {
        case .hit: say(.afterHit)
        case .split: say(.afterSplit)
        default: break
        }
    }

    public mutating func resolveInsurance(takes: Bool) {
        table.resolveInsurance(userTakes: takes)
    }

    /// Moves to the next round of the scenario; `false` after the last one.
    public mutating func nextRound() -> Bool {
        guard !isDealt, !isLastRound else { return false }
        round += 1
        last = nil
        note = scenario.note(for: .start, round: round)?.text
        return true
    }

    /// A note for the cue replaces the current one; with none, the current note stays, except after a round, which
    /// leaves the table without one.
    private mutating func say(_ cue: IntroScenario.Cue, outcome: Round.Outcome? = nil, insured: Bool = false) {
        if let found = scenario.note(for: cue, outcome: outcome, insured: insured, round: round) {
            note = found.text
        } else if cue == .settled {
            note = nil
        }
    }
}
