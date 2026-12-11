import BlackjackCore

/// Rounds played by the engine, for the demos of "When counting makes sense": a table of players using basic
/// strategy, dealt from a ``Shoe`` with a cut card or from a continuous shuffling machine.
///
/// The true count before each round is what a perfect counter knows: the running count of every card that left
/// the shoe since the shuffle (the discard tray), divided by the decks remaining, floored (``TrueCount``). With a
/// machine the cards of each round go back in, so nothing stays out and the true count stays at zero.
public struct CountingSimulation: Sendable {
    public let rules: RuleSet
    public let system: CountingSystem
    public let advisor: StrategyAdvisor
    /// Players at the table, each betting one unit.
    public let players: Int

    public init(rules: RuleSet = .standard, system: CountingSystem = .hiLo, advisor: StrategyAdvisor, players: Int = 3)
    {
        precondition(players > 0, "A table needs a player")
        self.rules = rules
        self.system = system
        self.advisor = advisor
        self.players = players
    }

    /// The true count before each of `rounds` rounds.
    public func trueCounts(mode: Shoe.Mode, rounds: Int, seed: UInt64) -> [Int] {
        var shoe = Shoe(decks: rules.decks, mode: mode, generator: SeededGenerator(seed: seed))
        var result: [Int] = []
        result.reserveCapacity(rounds)
        for _ in 0..<rounds {
            if shoe.needsShuffle { shoe.shuffle() }
            var counter = Counter(system: system, decks: rules.decks)
            counter.count(shoe.discards)
            result.append(TrueCount.value(runningCount: counter.runningCount, cardsRemaining: shoe.cardsRemaining))
            shoe = play(shoe)
        }
        return result
    }

    /// The share of `rounds` rounds that start at a true count of `trueCount` or more, with the cut card after
    /// `penetration` of the cards.
    public func share(atLeast trueCount: Int, penetration: Double, rounds: Int, seed: UInt64) -> Double {
        let counts = trueCounts(mode: .cutCard(penetration: penetration), rounds: rounds, seed: seed)
        return Double(counts.count { $0 >= trueCount }) / Double(max(counts.count, 1))
    }

    /// One round with every player on basic strategy and no insurance; the shoe after it.
    private func play(_ shoe: Shoe) -> Shoe {
        var shoe = shoe
        // A round never runs out of cards before the cut card; a shoe dealt to the end is shuffled and tried again.
        for _ in 0..<2 {
            do {
                var round = try Round(rules: rules, shoe: shoe, bets: Array(repeating: 1, count: players))
                if round.phase == .insurance { try round.resolveInsurance() }
                while case .player(let spot, let hand) = round.phase {
                    let hands = round.spots[spot].hands
                    try round.perform(
                        advisor.action(
                            for: hands[hand].hand, dealerUpCard: round.dealerUpCard.rank, handsOnSpot: hands.count))
                }
                return round.shoe
            } catch {
                shoe.shuffle()
            }
        }
        return shoe
    }
}
