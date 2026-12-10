import Foundation
import SwiftData
import Testing

@testable import BlackjackTrainer

@MainActor
@Suite("App settings")
struct AppSettingsTests {
    /// Empty defaults of the test's own, so nothing is read from or written to the app's.
    private func emptyDefaults(_ name: String) throws -> UserDefaults {
        let suite = "tests.settings.\(name)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test("The introduction is shown until it has been seen")
    func onboardingShownOnce() throws {
        let defaults = try emptyDefaults("onboarding")
        let settings = AppSettings(defaults: defaults)
        #expect(!settings.hasSeenOnboarding)

        settings.hasSeenOnboarding = true

        #expect(AppSettings(defaults: defaults).hasSeenOnboarding)
    }

    @Test("Reset progress keeps the introduction seen")
    func resetKeepsOnboarding() throws {
        let defaults = try emptyDefaults("reset")
        AppSettings(defaults: defaults).hasSeenOnboarding = true
        let container: ModelContainer = try .training(inMemory: true)

        try TrainingStore(container: container).reset()

        #expect(AppSettings(defaults: defaults).hasSeenOnboarding)
    }
}
