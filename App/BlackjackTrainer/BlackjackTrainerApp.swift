import DesignSystem
import OSLog
import SwiftData
import SwiftUI

@main
struct BlackjackTrainerApp: App {
    @State private var settings = AppSettings()
    @State private var training: TrainingStore
    private let container: ModelContainer

    init() {
        let container: ModelContainer
        do {
            container = try .training()
        } catch {
            // A store that cannot be opened must not stop the app from starting: train without saving instead.
            Logger.persistence.error("Training data could not be opened, using memory only: \(error)")
            container = try! .training(inMemory: true)
        }
        self.container = container
        _training = State(initialValue: TrainingStore(container: container))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(training)
                .environment(\.hapticsEnabled, settings.hapticsEnabled)
        }
        .modelContainer(container)
    }
}

extension Logger {
    /// Saving and loading training data.
    static let persistence = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "BlackjackTrainer", category: "Persistence")
}
