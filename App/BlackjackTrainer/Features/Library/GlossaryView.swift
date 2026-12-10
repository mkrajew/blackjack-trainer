import DesignSystem
import SwiftUI
import TrainingKit

/// Blackjack and card counting terms in alphabetical order, searchable by name or definition.
struct GlossaryView: View {
    @State private var query: String

    private let entries: [Entry]

    init(query: String = "") {
        _query = State(initialValue: query)
        let terms = (try? Glossary.builtIn().terms) ?? []
        entries = terms.map { term in
            Entry(
                id: term.id,
                name: String(localized: String.LocalizationValue(term.term)),
                definition: String(localized: String.LocalizationValue(term.definition)))
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private struct Entry: Identifiable {
        let id: String
        let name: String
        let definition: String
    }

    private var matches: [Entry] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return entries }
        // Terms named like the query come before terms that only mention it.
        let named = entries.filter { $0.name.localizedStandardContains(text) }
        let mentioned = entries.filter {
            !$0.name.localizedStandardContains(text) && $0.definition.localizedStandardContains(text)
        }
        return named + mentioned
    }

    var body: some View {
        List(matches) { entry in
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(entry.name)
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.textPrimary)
                Text(entry.definition)
                    .font(.subheadline)
                    .foregroundStyle(Palette.textSecondary)
            }
            .accessibilityElement(children: .combine)
        }
        .overlay {
            if matches.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .navigationTitle("Glossary")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
    }
}

#Preview {
    NavigationStack {
        GlossaryView()
    }
}

#Preview("Searching, dark") {
    NavigationStack {
        GlossaryView(query: "count")
    }
    .preferredColorScheme(.dark)
}
