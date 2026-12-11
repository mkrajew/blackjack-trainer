import BlackjackCore
import Foundation
import Observation
import TrainingKit

/// The user's settings: table rules, counting system, bet ramp and haptics, kept in `UserDefaults`, along with whether the
/// introduction has been shown.
///
/// The app creates one at its root and puts it in the environment, so the Settings screen and, later, every drill
/// read the same rules. Results and progress are not settings; they go to SwiftData with TrainingKit.
@Observable
final class AppSettings {
    /// The counting system used until the user picks another one.
    static let defaultCountingSystemID = "hi-lo"

    private enum Key {
        static let rules = "settings.rules"
        static let countingSystemID = "settings.countingSystemID"
        static let betRamp = "settings.betRamp"
        static let hapticsEnabled = "settings.hapticsEnabled"
        static let unlocksAllChapters = "settings.unlocksAllChapters"
        static let hasSeenOnboarding = "settings.hasSeenOnboarding"
    }

    /// The table rules; `RuleSet.standard` (D9) until changed.
    var rules: RuleSet {
        didSet { saveRules() }
    }

    /// The `id` of a built-in `CountingSystem`.
    var countingSystemID: String {
        didSet { defaults.set(countingSystemID, forKey: Key.countingSystemID) }
    }

    /// Betting units per true count (D20 C1); `BetRamp.standard` until changed. Always valid: a stored ramp that
    /// is not is normalised when read.
    var betRamp: BetRamp {
        didSet { saveBetRamp() }
    }

    /// Whether the app plays haptics; DesignSystem reads it through the `hapticsEnabled` environment value.
    var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Key.hapticsEnabled) }
    }

    /// Developer setting: Practice offers the drills of every available chapter, and the Learn map opens every
    /// locked chapter with its lessons and exam, so they can be tried without passing the exams before them.
    /// Changes nothing in the training record.
    var unlocksAllChapters: Bool {
        didSet { defaults.set(unlocksAllChapters, forKey: Key.unlocksAllChapters) }
    }

    /// Whether the user finished or skipped the introduction; `false` shows it. It is not training data, so
    /// "Reset progress" keeps it.
    var hasSeenOnboarding: Bool {
        didSet { defaults.set(hasSeenOnboarding, forKey: Key.hasSeenOnboarding) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        rules = Self.savedRules(in: defaults) ?? .standard
        countingSystemID = defaults.string(forKey: Key.countingSystemID) ?? Self.defaultCountingSystemID
        betRamp = Self.savedBetRamp(in: defaults) ?? .standard
        hapticsEnabled = defaults.object(forKey: Key.hapticsEnabled) as? Bool ?? true
        unlocksAllChapters = defaults.bool(forKey: Key.unlocksAllChapters)
        hasSeenOnboarding = defaults.bool(forKey: Key.hasSeenOnboarding)
    }

    /// Saved rules, or `nil` if there are none or they no longer decode (decoding validates them).
    private static func savedRules(in defaults: UserDefaults) -> RuleSet? {
        guard let data = defaults.data(forKey: Key.rules) else { return nil }
        return try? JSONDecoder().decode(RuleSet.self, from: data)
    }

    private static func savedBetRamp(in defaults: UserDefaults) -> BetRamp? {
        guard let data = defaults.data(forKey: Key.betRamp),
            let ramp = try? JSONDecoder().decode(BetRamp.self, from: data), !ramp.units.isEmpty
        else { return nil }
        return ramp.normalized()
    }

    private func saveBetRamp() {
        guard let data = try? JSONEncoder().encode(betRamp) else { return }
        defaults.set(data, forKey: Key.betRamp)
    }

    private func saveRules() {
        guard let data = try? JSONEncoder().encode(rules) else { return }
        defaults.set(data, forKey: Key.rules)
    }
}

extension AppSettings {
    /// Fresh default settings for previews, kept apart from the app's own, with the introduction already seen.
    static var preview: AppSettings {
        let suite = "preview.settings"
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let settings = AppSettings(defaults: defaults)
        settings.hasSeenOnboarding = true
        return settings
    }
}
