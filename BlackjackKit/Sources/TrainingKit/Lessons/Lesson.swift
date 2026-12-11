import BlackjackCore

/// A short story-like lesson: cards swiped one after another, ending in a summary that works as a cheat sheet.
/// Defined as data in `Resources/Lessons/lessons.json`; every text is a String Catalog key.
public struct Lesson: Hashable, Sendable, Identifiable {
    public var id: String
    /// Id of the ``Chapter`` the lesson belongs to.
    public var chapter: String
    /// String Catalog key of the title.
    public var title: String
    public var cards: [LessonCard]
}

/// One idea: a title and the blocks under it, shown top to bottom.
public struct LessonCard: Hashable, Sendable, Identifiable {
    /// Unique within its lesson.
    public var id: String
    /// String Catalog key of the title.
    public var title: String
    public var blocks: [LessonBlock]
}

public enum LessonBlock: Hashable, Sendable {
    /// A paragraph, as a String Catalog key.
    case text(String)
    /// A still illustration, with an optional caption key.
    case image(LessonImage, caption: String?)
    case animation(LessonAnimation)
    /// A demo the user plays with.
    case interactive(LessonDemo)
    /// A check question. It is not graded and nothing is stored.
    case question(LessonQuestion)
    /// The cheat sheet: one String Catalog key per line.
    case summary([String])
}

/// What an `image` block draws. Cards, totals, chart cells and count values come from the engine, so a lesson
/// cannot disagree with the drills.
public enum LessonImage: Hashable, Sendable {
    /// Cards side by side, optionally with the hand's total.
    case cards([Card], showsTotal: Bool)
    /// Rows of the basic strategy chart of the standard table.
    case strategyChart([StrategyChart.Row])
    /// What the letters in the chart mean.
    case chartLegend
    /// Which cards count +1, 0 and −1 in Hi-Lo.
    case countValues
}

/// An `animation` block: cards that arrive one by one.
public struct LessonAnimation: Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable, CaseIterable, Decodable {
        /// The opening deal of a round, in dealing order: player, dealer, player, dealer's hole card.
        case deal
        /// Cards shown one at a time with the running count after each.
        case countAlong
    }

    public var kind: Kind
    public var cards: [Card]

    public init(kind: Kind, cards: [Card]) {
        self.kind = kind
        self.cards = cards
    }
}

/// The interactive demos the app can show, by the id used in lesson data.
public enum LessonDemo: String, Hashable, Sendable, CaseIterable, Decodable {
    /// Add cards to a hand and watch its total, soft or hard.
    case handValue
    /// Turn cards one at a time and follow the Hi-Lo running count.
    case runningCount
    /// Set a running count and decks remaining and see the true count, floored.
    case trueCount
    /// 100 rounds from a shoe and from a continuous shuffling machine, with the true count of each round.
    case shoeVersusMachine
    /// Move the cut card and see how often the true count reaches +2.
    case penetration
}

public struct LessonQuestion: Hashable, Sendable, Decodable {
    /// String Catalog key of the question.
    public var prompt: String
    /// String Catalog keys of the answers, at least two.
    public var options: [String]
    /// Index of the right answer in ``options``.
    public var answer: Int
    /// String Catalog key of why it is right, shown after any answer.
    public var explanation: String
}

extension Lesson {
    /// Every String Catalog key the lesson shows, in reading order.
    public var localizationKeys: [String] {
        [title]
            + cards.flatMap { card in
                [card.title]
                    + card.blocks.flatMap { block -> [String] in
                        switch block {
                        case .text(let key): [key]
                        case .image(_, let caption): caption.map { [$0] } ?? []
                        case .animation, .interactive: []
                        case .question(let question):
                            [question.prompt] + question.options + [question.explanation]
                        case .summary(let points): points
                        }
                    }
            }
    }
}

extension Lesson: Decodable {}

extension LessonCard: Decodable {}

extension LessonBlock: Decodable {
    private enum CodingKeys: String, CodingKey {
        case type, text, image, caption, cards, total, rows, animation, demo, points
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .type) {
        case "text":
            self = .text(try container.decode(String.self, forKey: .text))
        case "image":
            let image: LessonImage
            switch try container.decode(String.self, forKey: .image) {
            case "cards":
                image = .cards(
                    try container.decode([Card].self, forKey: .cards),
                    showsTotal: try container.decodeIfPresent(Bool.self, forKey: .total) ?? false
                )
            case "strategyChart":
                let codes = try container.decode([String].self, forKey: .rows)
                image = .strategyChart(
                    try codes.map { code in
                        guard let row = StrategyChart.Row(lessonCode: code) else {
                            throw DecodingError.dataCorruptedError(
                                forKey: .rows, in: container, debugDescription: "Unknown chart row \(code)")
                        }
                        return row
                    })
            case "chartLegend":
                image = .chartLegend
            case "countValues":
                image = .countValues
            case let name:
                throw DecodingError.dataCorruptedError(
                    forKey: .image, in: container, debugDescription: "Unknown image \(name)")
            }
            self = .image(image, caption: try container.decodeIfPresent(String.self, forKey: .caption))
        case "animation":
            self = .animation(
                LessonAnimation(
                    kind: try container.decode(LessonAnimation.Kind.self, forKey: .animation),
                    cards: try container.decode([Card].self, forKey: .cards)
                ))
        case "interactive":
            self = .interactive(try container.decode(LessonDemo.self, forKey: .demo))
        case "question":
            self = .question(try LessonQuestion(from: decoder))
        case "summary":
            self = .summary(try container.decode([String].self, forKey: .points))
        case let type:
            throw DecodingError.dataCorruptedError(
                forKey: .type, in: container, debugDescription: "Unknown block type \(type)")
        }
    }
}

extension StrategyChart.Row {
    /// A row as lesson data writes it: `hard:16`, `soft:18` or `pair:8` (`pair:T`, `pair:A`).
    init?(lessonCode: String) {
        let parts = lessonCode.split(separator: ":").map(String.init)
        guard parts.count == 2 else { return nil }
        let row: StrategyChart.Row
        switch parts[0] {
        case "hard":
            guard let total = Int(parts[1]) else { return nil }
            row = .hard(total)
        case "soft":
            guard let total = Int(parts[1]) else { return nil }
            row = .soft(total)
        case "pair":
            guard let rank = Rank(code: parts[1]) else { return nil }
            row = .pair(rank)
        default:
            return nil
        }
        guard StrategyChart.allRows.contains(row) else { return nil }
        self = row
    }
}
