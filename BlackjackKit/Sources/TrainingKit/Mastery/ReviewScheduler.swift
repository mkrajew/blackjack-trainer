import BlackjackCore
import Foundation

/// Picks the next item to practise and keeps the mastery book up to date during a session (D18 B4, B5).
///
/// Order, from the candidates the drill offers:
/// 1. a missed item whose gap of other questions is over (the one missed first);
/// 2. items due for review, lowest box first, then the earliest due;
/// 3. new items, at random;
/// 4. the rest at random, lower boxes more likely (weight: highest box + 1 − box).
///
/// A missed item waits for 3–5 other questions before it comes back and the same item is never asked twice in a
/// row, unless nothing else is left. Random choices come from a seeded generator, so a seed replays a session.
public struct ReviewScheduler: Sendable {
    private struct Retry: Hashable, Sendable {
        var item: String
        /// The number of the first question it may be.
        var eligibleAt: Int
    }

    public private(set) var book: MasteryBook
    public let config: MasteryConfig
    private var generator: SeededGenerator
    /// Questions served so far.
    private var served = 0
    private var lastItem: String?
    private var retries: [Retry] = []

    public init(book: MasteryBook = MasteryBook(), config: MasteryConfig = .standard, generator: SeededGenerator) {
        self.book = book
        self.config = config
        self.generator = generator
    }

    /// The next item from the candidates, or `nil` when there are none.
    public mutating func next(from candidates: [String], at date: Date) -> String? {
        let number = served + 1
        let offered = Set(candidates)
        let waiting = retries.filter { offered.contains($0.item) && $0.item != lastItem }
        let open = candidates.filter { $0 != lastItem && !retries.map(\.item).contains($0) }
        guard
            let item = waiting.filter({ $0.eligibleAt <= number }).min(by: { $0.eligibleAt < $1.eligibleAt })?.item
                ?? mostDue(open, at: date)
                ?? randomNew(open)
                ?? weightedSeen(open)
                ?? waiting.min(by: { $0.eligibleAt < $1.eligibleAt })?.item
                ?? lastItem.flatMap({ offered.contains($0) ? $0 : nil })
        else { return nil }
        served = number
        lastItem = item
        return item
    }

    /// Adds the verdict on the item just asked: updates the book and, after a miss, queues the item to come back.
    public mutating func record(_ item: String, correct: Bool, at date: Date) {
        book.record(item, correct: correct, at: date, config: config)
        retries.removeAll { $0.item == item }
        if !correct {
            let gap = config.retryGap.lowerBound + generator.uniform(below: config.retryGap.count)
            retries.append(Retry(item: item, eligibleAt: served + gap + 1))
        }
    }

    private func mostDue(_ items: [String], at date: Date) -> String? {
        items.compactMap { item in book[item].flatMap { $0.due <= date ? (item, $0) : nil } }
            .min { ($0.1.box, $0.1.due) < ($1.1.box, $1.1.due) }?.0
    }

    private mutating func randomNew(_ items: [String]) -> String? {
        let new = items.filter { book[$0] == nil }
        return new.isEmpty ? nil : new[generator.uniform(below: new.count)]
    }

    /// Items reach this step only once no new item is left, so every one has a record.
    private mutating func weightedSeen(_ items: [String]) -> String? {
        let weighted = items.compactMap { item in book[item].map { (item, config.maxBox + 1 - $0.box) } }
        guard !weighted.isEmpty else { return nil }
        var total = 0
        let cumulative = weighted.map { _, weight in
            total += weight
            return total
        }
        let pick = generator.uniform(below: total)
        return weighted[cumulative.firstIndex { pick < $0 }!].0
    }
}
