import SwiftUI
import TrainingKit

/// The app's main tabs.
enum AppTab: String {
    case learn
    case practice
    case voice
    case stats
    case library
}

/// The tab bar. Each tab owns its own `NavigationStack`; settings open from a gear button in every tab.
///
/// Continue sits in the tab view's bottom accessory. Lessons, practice sessions and exams started from Continue or
/// the Learn map open here as full-screen covers.
struct RootView: View {
    @SceneStorage("selectedTab") private var selectedTab: AppTab = .learn
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingStore.self) private var training
    @State private var destination: LearnDestination?

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Learn", systemImage: "graduationcap", value: .learn) {
                LearnView(open: { destination = $0 })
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
        .tabViewBottomAccessory {
            ContinueAccessory(
                step: LearningPath(training: training, rules: settings.rules)?.next,
                onContinue: { destination = LearningPath.destination(of: $0) },
                onPractice: { selectedTab = .practice }
            )
        }
        .fullScreenCover(item: $destination) { destination in
            switch destination {
            case .lesson(let lesson): LessonView(lesson: lesson)
            case .practice(let setup): DrillSessionView(setup: setup)
            case .exam(let chapter): ExamSessionView(chapter: chapter)
            }
        }
    }
}

#Preview {
    RootView()
        .previewEnvironment()
}
