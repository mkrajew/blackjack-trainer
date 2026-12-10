import Foundation

/// The lessons shipped with the app, validated on load.
public struct LessonLibrary: Hashable, Sendable {
    public enum ValidationError: Error, Hashable, Sendable {
        case duplicateID(String)
        /// A lesson has between ``cardCount`` cards.
        case cardCount(lesson: String, Int)
        case emptyCard(lesson: String, card: String)
        /// A blank text key, or a block with nothing to show.
        case emptyBlock(lesson: String, card: String)
        /// Fewer than two answers, or the right one is not among them.
        case invalidQuestion(lesson: String, card: String)
        /// The last card, and no other, holds the summary.
        case summaryNotLast(lesson: String)
    }

    public enum LoadError: Error, Hashable, Sendable {
        case notFound(String)
    }

    /// LEARNING.md: 5–8 cards, 2–3 minutes.
    public static let cardCount = 5...8

    /// In the order they are meant to be read.
    public let lessons: [Lesson]

    public init(lessons: [Lesson]) throws(ValidationError) {
        try Self.validate(lessons)
        self.lessons = lessons
    }

    /// Decodes and validates lessons from JSON: `{ "lessons": [ … ] }`.
    public init(jsonData: Data) throws {
        struct File: Decodable { var lessons: [Lesson] }
        let file = try JSONDecoder().decode(File.self, from: jsonData)
        try self.init(lessons: file.lessons)
    }

    /// The lessons shipped in the package.
    public static func builtIn() throws -> LessonLibrary {
        guard let url = Bundle.module.url(forResource: "lessons", withExtension: "json", subdirectory: "Lessons")
        else { throw LoadError.notFound("lessons") }
        return try LessonLibrary(jsonData: Data(contentsOf: url))
    }

    public func lesson(_ id: String) -> Lesson? {
        lessons.first { $0.id == id }
    }

    /// The lessons of a chapter, in reading order.
    public func lessons(inChapter chapter: String) -> [Lesson] {
        lessons.filter { $0.chapter == chapter }
    }

    // MARK: - Validation

    private static func validate(_ lessons: [Lesson]) throws(ValidationError) {
        var ids: Set<String> = []
        for lesson in lessons {
            guard ids.insert(lesson.id).inserted else { throw .duplicateID(lesson.id) }
            guard cardCount.contains(lesson.cards.count) else {
                throw .cardCount(lesson: lesson.id, lesson.cards.count)
            }
            var cardIDs: Set<String> = []
            for (index, card) in lesson.cards.enumerated() {
                guard cardIDs.insert(card.id).inserted else { throw .duplicateID("\(lesson.id)/\(card.id)") }
                guard !card.blocks.isEmpty, !card.title.isEmpty else {
                    throw .emptyCard(lesson: lesson.id, card: card.id)
                }
                for block in card.blocks {
                    try validate(block, lesson: lesson.id, card: card.id)
                }
                let hasSummary = card.blocks.contains { if case .summary = $0 { true } else { false } }
                guard hasSummary == (index == lesson.cards.count - 1) else {
                    throw .summaryNotLast(lesson: lesson.id)
                }
            }
        }
    }

    private static func validate(_ block: LessonBlock, lesson: String, card: String) throws(ValidationError) {
        let isComplete =
            switch block {
            case .text(let key): !key.isEmpty
            case .image(.cards(let cards, _), _): !cards.isEmpty
            case .image(.strategyChart(let rows), _): !rows.isEmpty
            case .image(.chartLegend, _), .image(.countValues, _), .interactive: true
            case .animation(let animation): !animation.cards.isEmpty
            case .question(let question):
                !question.prompt.isEmpty && !question.explanation.isEmpty && !question.options.contains("")
            case .summary(let points): !points.isEmpty && !points.contains("")
            }
        guard isComplete else { throw .emptyBlock(lesson: lesson, card: card) }
        if case .question(let question) = block {
            guard question.options.count >= 2, question.options.indices.contains(question.answer) else {
                throw .invalidQuestion(lesson: lesson, card: card)
            }
        }
    }
}
