import Foundation

@testable import BlackjackCore

/// Loads a JSON test vector file from the test bundle's `Vectors` folder.
func loadVectors<T: Decodable>(_ name: String, as type: T.Type = T.self) throws -> T {
    guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors") else {
        throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: "Vectors/\(name).json"])
    }
    return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
}

/// Cards for rank codes, with suits cycled so the hand is valid; suits never matter for totals.
func cards(_ codes: [String]) -> [Card] {
    codes.enumerated().map { index, code in
        guard let rank = Rank(code: code) else { fatalError("Unknown rank code \(code) in a test vector") }
        return Card(rank, Suit.allCases[index % Suit.allCases.count])
    }
}
