import Testing

@testable import BlackjackCore

@Suite("Seeded random number generator")
struct SeededGeneratorTests {
    @Test("Matches the SplitMix64 reference output for seed 0")
    func referenceVector() {
        var generator = SeededGenerator(seed: 0)
        #expect(generator.next() == 0xE220_A839_7B1D_CDAF)
        #expect(generator.next() == 0x6E78_9E6A_A1B9_65F4)
        #expect(generator.next() == 0x06C4_5D18_8009_454F)
    }

    @Test("The same seed gives the same sequence; another seed does not")
    func determinism() {
        var first = SeededGenerator(seed: 42)
        var second = SeededGenerator(seed: 42)
        var other = SeededGenerator(seed: 43)
        let a = (0..<100).map { _ in first.next() }
        let b = (0..<100).map { _ in second.next() }
        let c = (0..<100).map { _ in other.next() }
        #expect(a == b)
        #expect(a != c)
        #expect(first.seed == 42)
    }

    @Test("uniform(below:) stays in range and reaches every value", arguments: [1, 2, 3, 13, 52, 312])
    func uniformRange(bound: Int) {
        var generator = SeededGenerator(seed: 7)
        var seen = Set<Int>()
        for _ in 0..<(bound * 60) {
            let value = generator.uniform(below: bound)
            #expect((0..<bound).contains(value))
            seen.insert(value)
        }
        #expect(seen.count == bound)
    }

    @Test("A shuffle is a permutation, pinned so macOS and Linux must agree")
    func pinnedShuffle() {
        var generator = SeededGenerator(seed: 42)
        var cards = Card.deck
        cards.reproducibleShuffle(using: &generator)
        #expect(Set(cards) == Set(Card.deck))
        // The shoe deals from the end, so these are the first cards a seed-42 single-deck shoe deals.
        #expect(
            cards.suffix(12).reversed().map(\.code) == [
                "Ah", "Tc", "2d", "5d", "3c", "3s", "Qc", "Qh", "3d", "2h", "Ks", "9d",
            ])
    }
}
