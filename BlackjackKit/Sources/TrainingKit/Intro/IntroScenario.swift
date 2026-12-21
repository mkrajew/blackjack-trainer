import BlackjackCore
import Foundation

/// One guided round of the introduction: a table, cards dealt in a fixed order and short notes from the coach that
/// appear at set moments, so a player who has never seen blackjack learns the game by playing it.
///
/// Defined as data in `Resources/Intro/intro.json`; every text is a String Catalog key. The cards, totals, results and
/// payouts all come from the engine; a scenario only chooses which cards come out and what the coach says.
public struct IntroScenario: Hashable, Sendable, Identifiable {
    /// A moment in a round when the coach can speak.
    public enum Cue: String, Hashable, Sendable, Decodable {
        /// At the empty table, before the deal.
        case start
        /// The dealer shows an ace and the player decides on insurance.
        case insurance
        /// The cards are dealt and the player is to act.
        case dealt
        /// The player took a card and may still act.
        case afterHit
        /// The player split a pair.
        case afterSplit
        /// The round is over and settled.
        case settled
    }

    /// What the coach says at a cue. The first note of a cue that matches the result wins.
    public struct Note: Hashable, Sendable {
        public var when: Cue
        /// For ``Cue/settled``: only when the player's first hand ended like this. `nil` matches any result.
        public var outcomes: [Round.Outcome]?
        /// For ``Cue/settled``: only when the player did (`true`) or did not (`false`) take insurance. `nil` matches
        /// both.
        public var insured: Bool?
        /// Only in this round of the scenario, counted from 1. `nil` matches every round.
        public var round: Int?
        /// String Catalog key.
        public var text: String

        public init(
            when: Cue, outcomes: [Round.Outcome]? = nil, insured: Bool? = nil, round: Int? = nil, text: String
        ) {
            self.when = when
            self.outcomes = outcomes
            self.insured = insured
            self.round = round
            self.text = text
        }
    }

    public var id: String
    /// Id of the ``Chapter`` the scenario belongs to.
    public var chapter: String
    /// String Catalog key of the title.
    public var title: String
    /// Spots at the table, the player's among them.
    public var seats: Int
    /// The player's spot, counted from the left.
    public var userSeat: Int
    /// The player's bet in units; every other spot bets one.
    public var bet: Int
    /// Rounds played in the scenario. The cards of the first round are fixed by ``cards``; later ones are random.
    public var rounds: Int
    /// The cards in dealing order: a card to each spot, the dealer's up card, a second card to each spot, the
    /// dealer's hole card, then every card drawn after. Empty for a random round. A shoe of random cards follows.
    public var cards: [Card]
    /// The only actions offered for the player's first decision of a round, if the scenario teaches one thing at a
    /// time. Later decisions offer everything the rules allow.
    public var only: Set<PlayerAction>?
    public var notes: [Note]

    public init(
        id: String, chapter: String, title: String, seats: Int = 1, userSeat: Int = 0, bet: Int = 2, rounds: Int = 1,
        cards: [Card] = [], only: Set<PlayerAction>? = nil, notes: [Note] = []
    ) {
        self.id = id
        self.chapter = chapter
        self.title = title
        self.seats = seats
        self.userSeat = userSeat
        self.bet = bet
        self.rounds = rounds
        self.cards = cards
        self.only = only
        self.notes = notes
    }

    /// The note for a cue, with the player's first hand result and whether the player took insurance for
    /// ``Cue/settled``.
    public func note(for cue: Cue, outcome: Round.Outcome? = nil, insured: Bool = false, round: Int = 1) -> Note? {
        notes.first { note in
            note.when == cue && (note.outcomes.map { outcome.map($0.contains) ?? false } ?? true)
                && (note.insured.map { $0 == insured } ?? true) && (note.round.map { $0 == round } ?? true)
        }
    }

    /// Every String Catalog key the scenario shows.
    public var localizationKeys: [String] { [title] + notes.map(\.text) }
}

extension IntroScenario: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id, chapter, title, seats, userSeat, bet, rounds, cards, only, notes
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        chapter = try container.decode(String.self, forKey: .chapter)
        title = try container.decode(String.self, forKey: .title)
        seats = try container.decodeIfPresent(Int.self, forKey: .seats) ?? 1
        userSeat = try container.decodeIfPresent(Int.self, forKey: .userSeat) ?? 0
        bet = try container.decodeIfPresent(Int.self, forKey: .bet) ?? 2
        rounds = try container.decodeIfPresent(Int.self, forKey: .rounds) ?? 1
        cards = try container.decodeIfPresent([Card].self, forKey: .cards) ?? []
        only = try container.decodeIfPresent(Set<PlayerAction>.self, forKey: .only)
        notes = try container.decodeIfPresent([Note].self, forKey: .notes) ?? []
    }
}

extension IntroScenario.Note: Decodable {
    private enum CodingKeys: String, CodingKey {
        case when, outcomes, insured, round, text
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        when = try container.decode(IntroScenario.Cue.self, forKey: .when)
        outcomes = try container.decodeIfPresent([Round.Outcome].self, forKey: .outcomes)
        insured = try container.decodeIfPresent(Bool.self, forKey: .insured)
        round = try container.decodeIfPresent(Int.self, forKey: .round)
        text = try container.decode(String.self, forKey: .text)
    }
}

/// The guided rounds shipped with the app, validated on load.
public struct IntroLibrary: Hashable, Sendable {
    public enum ValidationError: Error, Hashable, Sendable {
        case duplicateID(String)
        /// A scenario needs at least one spot, the player's spot among them, a positive bet and a round.
        case invalidTable(scenario: String)
        /// A fixed deal that does not hold the first deal (a card each, the up card, a card each, the hole card).
        case incompleteDeal(scenario: String)
        /// A blank text key or an empty list of actions.
        case emptyNote(scenario: String)
    }

    public enum LoadError: Error, Hashable, Sendable {
        case notFound(String)
    }

    /// In the order they are meant to be played.
    public let scenarios: [IntroScenario]

    public static let empty = IntroLibrary(unchecked: [])

    public init(scenarios: [IntroScenario]) throws(ValidationError) {
        try Self.validate(scenarios)
        self.scenarios = scenarios
    }

    private init(unchecked scenarios: [IntroScenario]) {
        self.scenarios = scenarios
    }

    /// Decodes and validates scenarios from JSON: `{ "scenarios": [ … ] }`.
    public init(jsonData: Data) throws {
        struct File: Decodable { var scenarios: [IntroScenario] }
        let file = try JSONDecoder().decode(File.self, from: jsonData)
        try self.init(scenarios: file.scenarios)
    }

    /// The scenarios shipped in the package.
    public static func builtIn() throws -> IntroLibrary {
        guard let url = Bundle.module.url(forResource: "intro", withExtension: "json", subdirectory: "Intro")
        else { throw LoadError.notFound("intro") }
        return try IntroLibrary(jsonData: Data(contentsOf: url))
    }

    public func scenario(_ id: String) -> IntroScenario? {
        scenarios.first { $0.id == id }
    }

    /// The scenarios of a chapter, in play order.
    public func scenarios(inChapter chapter: String) -> [IntroScenario] {
        scenarios.filter { $0.chapter == chapter }
    }

    private static func validate(_ scenarios: [IntroScenario]) throws(ValidationError) {
        var ids: Set<String> = []
        for scenario in scenarios {
            guard ids.insert(scenario.id).inserted else { throw .duplicateID(scenario.id) }
            guard scenario.seats >= 1, (0..<scenario.seats).contains(scenario.userSeat), scenario.bet > 0,
                scenario.rounds >= 1
            else { throw .invalidTable(scenario: scenario.id) }
            guard scenario.cards.isEmpty || scenario.cards.count >= 2 * scenario.seats + 2 else {
                throw .incompleteDeal(scenario: scenario.id)
            }
            guard !scenario.title.isEmpty, scenario.only?.isEmpty != true,
                !scenario.notes.contains(where: { $0.text.isEmpty })
            else { throw .emptyNote(scenario: scenario.id) }
        }
    }
}
