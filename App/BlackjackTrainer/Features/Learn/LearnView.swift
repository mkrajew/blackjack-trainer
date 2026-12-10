import SwiftUI

/// Learn tab: the map of chapters with milestones and Continue. Placeholder until Stage 5.
struct LearnView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Your learning path",
                systemImage: "map",
                description: Text("Chapters, lessons and exams will appear here.")
            )
            .navigationTitle("Learn")
            .settingsToolbarButton()
        }
    }
}

#Preview {
    LearnView()
        .environment(AppSettings.preview)
}
