import SwiftUI

/// The app's main tabs.
enum AppTab: String {
    case learn
    case practice
    case voice
    case stats
    case library
}

/// The tab bar. Each tab owns its own `NavigationStack`; settings open from a gear button in every tab.
struct RootView: View {
    @SceneStorage("selectedTab") private var selectedTab: AppTab = .learn

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Learn", systemImage: "graduationcap", value: .learn) {
                LearnView()
            }
            Tab("Practice", systemImage: "target", value: .practice) {
                PracticeView()
            }
            Tab("Voice", systemImage: "waveform", value: .voice) {
                VoiceView()
            }
            Tab("Stats", systemImage: "chart.bar.xaxis", value: .stats) {
                StatsView()
            }
            Tab("Library", systemImage: "books.vertical", value: .library) {
                LibraryView()
            }
        }
    }
}

#Preview {
    RootView()
        .environment(AppSettings.preview)
}
