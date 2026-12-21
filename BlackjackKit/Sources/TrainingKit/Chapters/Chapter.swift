import Foundation

/// One chapter of the learning path: its drills, the milestones on its progress bar and the exam that unlocks the
/// next chapter. Defined as data in `Resources/Chapters/chapters.json`; titles are String Catalog keys.
public struct Chapter: Hashable, Sendable, Identifiable {
    public var id: String
    /// Position on the path, from 1.
    public var number: Int
    /// String Catalog key of the title.
    public var title: String
    /// `false` for a chapter shown on the map as coming later (D18 E5).
    public var isAvailable: Bool
    /// The introduction: guided rounds (``IntroScenario``) instead of drills, and no exam. It is passed by playing
    /// them all, or by skipping it (D23).
    public var isIntroduction = false
    public var drills: [DrillKind]
    public var milestones: [Milestone]
    public var exam: Exam?
}

/// A step on a chapter's progress bar, e.g. "Hard hands ✓".
public struct Milestone: Hashable, Sendable, Identifiable {
    public enum Criterion: Hashable, Sendable {
        /// At least this share of the category's strategy situations mastered.
        case mastery(StrategySituation.Category, share: Double)
        /// At least this share of a deviation group's situations mastered; reached at once if the table's rules
        /// leave the group empty (D21).
        case deviationMastery(DeviationSituation.Group, share: Double)
        /// The drill's adaptive level has reached this level at least once.
        case level(DrillKind, Int)
    }

    public var id: String
    /// String Catalog key of the title.
    public var title: String
    public var criterion: Criterion
}

/// A chapter exam: one drill at a fixed level, no adaptation and no feedback (D18 E2, E4). Test-out is the same
/// exam (E6); it can be retried any number of times (E8).
///
/// The casino table exam (D22 E3) counts rounds, not questions, because splits and insurance change how many
/// answers a round asks: ``questions`` is its rounds, ``checks`` its count checks, ``passAt`` the count checks that
/// must be right and ``passShare`` the share of bets, plays and insurance answers that must be right.
public struct Exam: Hashable, Sendable {
    public var drill: DrillKind
    public var level: Int
    /// Questions in the exam; a deck countdown asks its checks and then the final question; rounds at the table.
    public var questions: Int
    /// Right answers needed to pass; right count checks at the table.
    public var passAt: Int
    /// Running count checks during a deck countdown; count checks at the table.
    public var checks: Int
    /// At the table: the share of the other answers needed to pass.
    public var passShare: Double?
}

extension Chapter: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id, number, title, drills, milestones, exam
        case isAvailable = "available"
        case isIntroduction = "introduction"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        number = try container.decode(Int.self, forKey: .number)
        title = try container.decode(String.self, forKey: .title)
        isAvailable = try container.decode(Bool.self, forKey: .isAvailable)
        isIntroduction = try container.decodeIfPresent(Bool.self, forKey: .isIntroduction) ?? false
        drills = try container.decodeIfPresent([DrillKind].self, forKey: .drills) ?? []
        milestones = try container.decodeIfPresent([Milestone].self, forKey: .milestones) ?? []
        exam = try container.decodeIfPresent(Exam.self, forKey: .exam)
    }
}

extension Milestone: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id, title, kind, category, group, share, drill, level
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        switch try container.decode(String.self, forKey: .kind) {
        case "mastery":
            criterion = .mastery(
                try container.decode(StrategySituation.Category.self, forKey: .category),
                share: try container.decode(Double.self, forKey: .share)
            )
        case "deviationMastery":
            criterion = .deviationMastery(
                try container.decode(DeviationSituation.Group.self, forKey: .group),
                share: try container.decode(Double.self, forKey: .share)
            )
        case "level":
            criterion = .level(
                try container.decode(DrillKind.self, forKey: .drill),
                try container.decode(Int.self, forKey: .level)
            )
        case let kind:
            throw DecodingError.dataCorruptedError(
                forKey: .kind, in: container, debugDescription: "Unknown milestone kind \(kind)")
        }
    }
}

extension Exam: Decodable {
    private enum CodingKeys: String, CodingKey {
        case drill, level, questions, passAt, checks, passShare
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        drill = try container.decode(DrillKind.self, forKey: .drill)
        level = try container.decode(Int.self, forKey: .level)
        questions = try container.decode(Int.self, forKey: .questions)
        passAt = try container.decode(Int.self, forKey: .passAt)
        checks = try container.decodeIfPresent(Int.self, forKey: .checks) ?? 0
        passShare = try container.decodeIfPresent(Double.self, forKey: .passShare)
    }
}
