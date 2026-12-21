import DesignSystem
import SwiftUI
import TrainingKit

/// The app's main tabs.
enum AppTab: String {
    case learn
    case practice
    case charts
    case stats
    case library
}

/// The tab bar. Each tab owns its own `NavigationStack`; settings open from a gear button in every tab.
///
/// Continue sits in the tab view's bottom accessory. Lessons, practice sessions and exams started from Continue or
/// the Learn map open here as full-screen covers. On first launch, and when Settings asks for it again, the
/// introduction takes the tab bar's place; its level question ends in one of those covers.
struct RootView: View {
    @SceneStorage("selectedTab") private var selectedTab: AppTab = .learn
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingStore.self) private var training
    @State private var destination: LearnDestination?

    var body: some View {
        Group {
            if settings.hasSeenOnboarding {
                tabs
            } else {
                OnboardingView(onFinish: finishOnboarding)
            }
        }
        .fullScreenCover(item: $destination) { destination in
            switch destination {
            case .lesson(let lesson): LessonView(lesson: lesson)
            case .intro(let scenario): IntroFlowView(start: scenario)
            case .practice(let setup): DrillSessionView(setup: setup)
            case .exam(let chapter): ExamSessionView(chapter: chapter)
            }
        }
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            Tab("Learn", systemImage: "graduationcap", value: .learn) {
                LearnView(open: { destination = $0 })
            }
            Tab("Practice", systemImage: "target", value: .practice) {
                PracticeView()
            }
            Tab("Charts", systemImage: "tablecells", value: .charts) {
                NavigationStack {
                    StrategyChartScreen()
                }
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
    }

    private func finishOnboarding(_ level: OnboardingLevel?) {
        selectedTab = .learn
        withAnimation(Motion.standard) {
            settings.hasSeenOnboarding = true
        }
        if level?.skipsIntroduction == true,
            let intro = try? Curriculum.builtIn().chapters.first(where: \.isIntroduction)
        {
            // If saving fails the introduction stays open on the Learn map and can be skipped from there.
            try? training.skipIntroduction(intro.id)
        }
        destination = level?.destination
    }
}

#Preview {
    RootView()
        .previewEnvironment()
}

#Preview("First launch") {
    let settings = AppSettings.preview
    settings.hasSeenOnboarding = false
    return RootView()
        .environment(settings)
        .environment(TrainingStore.preview())
}
