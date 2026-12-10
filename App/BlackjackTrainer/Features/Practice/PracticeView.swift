import SwiftUI

/// Practice tab: any drill from unlocked chapters with custom settings. Placeholder until Stage 5.
struct PracticeView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Free practice",
                systemImage: "target",
                description: Text("Practice any drill from an unlocked chapter with your own settings.")
            )
            .navigationTitle("Practice")
            .settingsToolbarButton()
        }
    }
}

#Preview {
    PracticeView()
        .environment(AppSettings.preview)
}
