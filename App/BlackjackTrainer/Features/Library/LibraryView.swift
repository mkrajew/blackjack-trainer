import SwiftUI

/// Library tab: lessons seen so far, interactive strategy charts, glossary. Placeholder until Stage 6.
struct LibraryView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Lessons and charts",
                systemImage: "books.vertical",
                description: Text("Lessons you have seen, interactive strategy charts and a glossary will appear here.")
            )
            .navigationTitle("Library")
            .settingsToolbarButton()
        }
    }
}

#Preview {
    LibraryView()
        .environment(AppSettings.preview)
}
