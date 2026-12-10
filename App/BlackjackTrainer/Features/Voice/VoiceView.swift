import SwiftUI

/// Voice tab: hands-free training. Placeholder until the voice stage (Stage 8).
struct VoiceView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Hands-free training",
                systemImage: "headphones",
                description: Text(
                    "Train with the screen locked: cards read aloud, count checks and strategy questions. Coming in a later version."
                )
            )
            .navigationTitle("Voice")
            .settingsToolbarButton()
        }
    }
}

#Preview {
    VoiceView()
        .environment(AppSettings.preview)
}
