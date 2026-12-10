import Foundation

/// A glossary entry. Both texts are String Catalog keys in the app.
public struct GlossaryTerm: Decodable, Hashable, Sendable, Identifiable {
    public let id: String
    public let term: String
    public let definition: String
}

/// The blackjack and card counting terms the Library explains, shipped as data and validated on load.
public struct Glossary: Hashable, Sendable {
    public enum ValidationError: Error, Hashable, Sendable {
        case empty
        case duplicateID(String)
        /// The keys of an entry are `glossary.<id>.term` and `glossary.<id>.definition`.
        case unexpectedKey(String)
    }

    public enum LoadError: Error, Hashable, Sendable {
        case notFound(String)
    }

    /// In file order; the app sorts them by their localized name.
    public let terms: [GlossaryTerm]

    public init(terms: [GlossaryTerm]) throws(ValidationError) {
        guard !terms.isEmpty else { throw .empty }
        var ids: Set<String> = []
        for entry in terms {
            guard !entry.id.isEmpty, ids.insert(entry.id).inserted else { throw .duplicateID(entry.id) }
            guard entry.term == "glossary.\(entry.id).term" else { throw .unexpectedKey(entry.term) }
            guard entry.definition == "glossary.\(entry.id).definition" else {
                throw .unexpectedKey(entry.definition)
            }
        }
        self.terms = terms
    }

    /// Decodes and validates a glossary from JSON: `{ "terms": [ … ] }`.
    public init(jsonData: Data) throws {
        struct File: Decodable { var terms: [GlossaryTerm] }
        try self.init(terms: JSONDecoder().decode(File.self, from: jsonData).terms)
    }

    /// The glossary shipped in the package.
    public static func builtIn() throws -> Glossary {
        guard let url = Bundle.module.url(forResource: "glossary", withExtension: "json", subdirectory: "Glossary")
        else { throw LoadError.notFound("glossary") }
        return try Glossary(jsonData: Data(contentsOf: url))
    }
}
