import BlackjackCore
import DesignSystem
import OSLog
import SwiftUI

/// Settings sheet: game rules, counting system, bet ramp and haptics, resetting progress, then the design system gallery, the
/// introduction and the version.
struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingStore.self) private var training
    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingReset = false
    @State private var resetFailed = false

    private static let countingSystems = (try? CountingSystem.builtIn()) ?? []

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                GameRulesSection(rules: $settings.rules)
                Section {
                    Picker("Counting system", selection: $settings.countingSystemID) {
                        ForEach(Self.countingSystems, id: \.id) { system in
                            Text(verbatim: system.name).tag(system.id)
                        }
                    }
                    .pickerStyle(.navigationLink)
                } header: {
                    Text("Counting")
                } footer: {
                    Text("More counting systems will come in a later version.")
                        .foregroundStyle(Palette.textSecondary)
                }
                Section {
                    NavigationLink {
                        BetRampView(ramp: $settings.betRamp)
                    } label: {
                        LabeledContent {
                            Text(settings.betRamp.spreadDescription)
                                .monospacedDigit()
                        } label: {
                            Text("Bet ramp", comment: "Settings row that opens the bet ramp")
                        }
                    }
                } header: {
                    Text("Betting", comment: "Settings section header")
                } footer: {
                    Text(
                        "How many units to bet at each true count, for the betting drills. Units only, never money.",
                        comment: "Settings footer under the bet ramp"
                    )
                    .foregroundStyle(Palette.textSecondary)
                }
                Section {
                    Toggle("Haptics", isOn: $settings.hapticsEnabled)
                } footer: {
                    Text("Taps you feel for right and wrong answers, count checks and keypad keys.")
                        .foregroundStyle(Palette.textSecondary)
                }
                Section {
                    Button("Reset progress", role: .destructive) {
                        isConfirmingReset = true
                    }
                } footer: {
                    Text("Deletes every session, answer, exam result and level. Your settings stay.")
                        .foregroundStyle(Palette.textSecondary)
                }
                Section {
                    Toggle("Unlock every chapter", isOn: $settings.unlocksAllChapters)
                    NavigationLink {
                        DesignSystemGallery()
                    } label: {
                        Label("Design system", systemImage: "swatchpalette")
                    }
                } header: {
                    Text("Developer")
                } footer: {
                    Text(
                        "Unlocking chapters lets you try their lessons, drills and exams before passing the exams before them. Your progress stays as it is."
                    )
                    .foregroundStyle(Palette.textSecondary)
                }
                Section("About") {
                    Button("Show introduction") {
                        // The introduction takes the tab bar's place, so this sheet closes first.
                        dismiss()
                        settings.hasSeenOnboarding = false
                    }
                    LabeledContent("Version", value: Bundle.main.appVersion)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Reset progress?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
                Button("Reset progress", role: .destructive, action: resetProgress)
            } message: {
                Text("All your training history and levels will be deleted. This cannot be undone.")
            }
            .alert("Progress could not be reset", isPresented: $resetFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Nothing was deleted. Try again later.")
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) {
                        dismiss()
                    }
                }
            }
        }
    }
}

/// The table rules of D9, each one changeable, with a way back to the defaults.
private struct GameRulesSection: View {
    @Binding var rules: RuleSet

    private static let deckCounts = [1, 2, 4, 6, 8]
    /// Rule keys (`RuleSet.strategyKey`) that a shipped basic strategy chart covers.
    private static let chartedRules = Set(((try? StrategyChart.builtIn()) ?? []).flatMap(\.rules))

    var body: some View {
        Section {
            SegmentedRow("Decks", selection: $rules.decks) {
                ForEach(Self.deckCounts, id: \.self) { decks in
                    Text(decks, format: .number).tag(decks)
                }
            }
            SegmentedRow("Dealer on soft 17", selection: $rules.dealerHitsSoft17) {
                Text("Stands", comment: "Dealer on soft 17: the dealer stands").tag(false)
                Text("Hits", comment: "Dealer on soft 17: the dealer takes another card").tag(true)
            }
            Toggle("Double after split", isOn: $rules.doubleAfterSplit)
            Toggle("Late surrender", isOn: lateSurrender)
            SegmentedRow("Blackjack pays", selection: $rules.blackjackPayout) {
                Text(verbatim: "3:2").tag(RuleSet.BlackjackPayout.threeToTwo)
                Text(verbatim: "6:5").tag(RuleSet.BlackjackPayout.sixToFive)
            }
            Stepper(value: penetrationPercent, in: 50...90, step: 5) {
                LabeledContent("Penetration") {
                    Text(rules.penetration, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit()
                }
            }
            Button("Restore defaults") {
                rules = .standard
            }
            .disabled(rules == .standard)
        } header: {
            Text("Game rules")
        } footer: {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if !Self.chartedRules.contains(rules.strategyKey) {
                    Label {
                        Text("No basic strategy chart covers these rules yet, so strategy drills cannot use them.")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                    }
                }
                Text("Penetration is how much of the shoe is dealt before it is shuffled.")
            }
            .foregroundStyle(Palette.textSecondary)
        }
    }

    private var lateSurrender: Binding<Bool> {
        Binding {
            rules.surrender == .late
        } set: { isOn in
            rules.surrender = isOn ? .late : .none
        }
    }

    /// Penetration in whole percent, so steps of 5 land on exact values (0.75, not 0.7500000000000002).
    private var penetrationPercent: Binding<Int> {
        Binding {
            Int((rules.penetration * 100).rounded())
        } set: { percent in
            rules.penetration = Double(percent) / 100
        }
    }
}

/// A setting with a few short choices: its title above a segmented control, so every choice is visible and one tap
/// picks it, with no menu to open.
private struct SegmentedRow<Value: Hashable, Choices: View>: View {
    let title: LocalizedStringKey
    @Binding var selection: Value
    let choices: Choices

    init(_ title: LocalizedStringKey, selection: Binding<Value>, @ViewBuilder choices: () -> Choices) {
        self.title = title
        _selection = selection
        self.choices = choices()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
            Picker(title, selection: $selection) {
                choices
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        .padding(.vertical, Spacing.xxs)
    }
}

extension SettingsView {
    private func resetProgress() {
        do {
            try training.reset()
        } catch {
            Logger.persistence.error("Reset progress failed: \(error)")
            resetFailed = true
        }
    }
}

extension Bundle {
    /// Marketing version and build number, for example "0.1.0 (1)". Not localized: it is a version string.
    fileprivate var appVersion: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}

#Preview("Default rules") {
    SettingsView()
        .previewEnvironment()
}

#Preview("Rules without a chart, dark") {
    let settings = AppSettings.preview
    settings.rules.decks = 2
    settings.rules.dealerHitsSoft17 = true
    return SettingsView()
        .environment(settings)
        .environment(TrainingStore.preview())
        .preferredColorScheme(.dark)
}
