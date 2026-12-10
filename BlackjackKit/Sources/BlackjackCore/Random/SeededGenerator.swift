/// A small, fast random number generator that gives the same sequence for the same seed on every platform
/// (SplitMix64, by Sebastiano Vigna).
///
/// Store the seed to replay a shoe or a drill exactly. Not for cryptography.
public struct SeededGenerator: RandomNumberGenerator, Hashable, Sendable {
    /// The seed this generator started from.
    public let seed: UInt64
    private var state: UInt64

    public init(seed: UInt64) {
        self.seed = seed
        self.state = seed
    }

    /// A generator with a seed from the system's random source.
    public static func random() -> SeededGenerator {
        SeededGenerator(seed: UInt64.random(in: .min ... .max))
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension RandomNumberGenerator {
    /// A uniformly distributed integer in `0..<bound`.
    ///
    /// The standard library's `next(upperBound:)` does not promise the same algorithm across Swift versions, so
    /// shuffles use this one (Lemire's multiply-and-reject method) to stay reproducible.
    public mutating func uniform(below bound: Int) -> Int {
        precondition(bound > 0, "bound must be positive")
        let range = UInt64(bound)
        let threshold = (0 &- range) % range
        while true {
            let (high, low) = next().multipliedFullWidth(by: range)
            if low >= threshold { return Int(high) }
        }
    }
}

extension MutableCollection where Self: RandomAccessCollection {
    /// Fisher–Yates shuffle that gives the same order for the same generator state on every platform.
    public mutating func reproducibleShuffle(using generator: inout some RandomNumberGenerator) {
        guard count > 1 else { return }
        var last = index(before: endIndex)
        while last > startIndex {
            let offset = generator.uniform(below: distance(from: startIndex, to: last) + 1)
            swapAt(index(startIndex, offsetBy: offset), last)
            formIndex(before: &last)
        }
    }
}
