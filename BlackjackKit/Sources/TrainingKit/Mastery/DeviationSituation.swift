import BlackjackCore

/// One side of one deviation: what the chapter 4 drill trains and keeps mastery for (D21).
///
/// Every deviation of the set appears twice, at or above its index and below it, so it counts as learned only once
/// the user knows both when to depart from basic strategy and when not to. The list is derived from the
/// ``DeviationSet``; nothing here holds an index of its own.
public struct DeviationSituation: Hashable, Sendable, Identifiable {
    /// The groups that join the drill one after another, most valuable first (D21).
    public enum Group: String, CaseIterable, Codable, Hashable, Sendable {
        /// The first five of the Illustrious 18, insurance among them.
        case keyPlays
        /// Numbers 6 to 12: mostly doubles, and 12 against a low card.
        case doublesAndTwelves
        /// The rest of the Illustrious 18.
        case remaining
        /// The Fab 4. Empty at a table without late surrender.
        case surrender
    }

    /// What the decision is about.
    public enum Subject: Hashable, Sendable {
        case insurance
        case play(StrategyChart.Row, dealer: Rank)
        case surrender(StrategyChart.Row, dealer: Rank)

        /// The player's hand, `nil` for insurance (any hand).
        public var row: StrategyChart.Row? {
            switch self {
            case .insurance: nil
            case .play(let row, _), .surrender(let row, _): row
            }
        }

        public var dealer: Rank {
            switch self {
            case .insurance: .ace
            case .play(_, let dealer), .surrender(_, let dealer): dealer
            }
        }
    }

    /// Which side of the index the true count is on.
    public enum Side: String, CaseIterable, Hashable, Sendable {
        case atOrAbove, below
    }

    /// The last ``DeviationSet/Play/order`` of the first two groups. Insurance is number 1.
    private static let lastKeyPlay = 5
    private static let lastDoubleOrTwelve = 12

    public let subject: Subject
    public let index: Int
    public let group: Group
    public let side: Side

    /// A stable key for mastery records, e.g. `dev-hard-16-vs-T-below` or `dev-insurance-atOrAbove`.
    public var id: String {
        let key =
            switch subject {
            case .insurance: "insurance"
            case .play(let row, let dealer): "\(Self.key(row))-vs-\(dealer.code)"
            case .surrender(let row, let dealer): "surrender-\(Self.key(row))-vs-\(dealer.code)"
            }
        return "dev-\(key)-\(side.rawValue)"
    }

    /// Both sides of every deviation that can come up under these rules, in the reference's order of value, the
    /// surrenders last.
    public static func all(in set: DeviationSet, rules: RuleSet) -> [DeviationSituation] {
        var entries: [(Subject, Int, Group)] = [(.insurance, set.insuranceIndex, .keyPlays)]
        entries += set.plays.sorted { $0.order < $1.order }.map { play in
            let group: Group =
                play.order <= lastKeyPlay
                ? .keyPlays : play.order <= lastDoubleOrTwelve ? .doublesAndTwelves : .remaining
            return (.play(play.row, dealer: play.dealer), play.index, group)
        }
        if rules.surrender == .late {
            entries += set.surrenders.sorted { $0.order < $1.order }.map {
                (.surrender($0.row, dealer: $0.dealer), $0.index, .surrender)
            }
        }
        return entries.flatMap { subject, index, group in
            Side.allCases.map { DeviationSituation(subject: subject, index: index, group: group, side: $0) }
        }
    }

    /// The situations of the shipped deviations for these rules and counting system, or none if there are no
    /// deviations for them.
    public static func builtIn(rules: RuleSet, countingSystem: String = "hi-lo") -> [DeviationSituation] {
        guard let set = try? DeviationSet.builtIn(countingSystem: countingSystem, rules: rules) else { return [] }
        return all(in: set, rules: rules)
    }

    private static func key(_ row: StrategyChart.Row) -> String {
        switch row {
        case .hard(let total): "hard-\(total)"
        case .soft(let total): "soft-\(total)"
        case .pair(let rank): "pair-\(rank.code)"
        }
    }
}
