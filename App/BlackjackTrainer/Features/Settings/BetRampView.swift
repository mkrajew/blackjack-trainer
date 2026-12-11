import DesignSystem
import SwiftUI
import TrainingKit

/// The bet ramp (D20 C1): one stepper per true count from +1 or less up to the last step. A step never goes below
/// the one before it; raising a step raises the ones after it to match.
struct BetRampView: View {
    @Binding var ramp: BetRamp

    var body: some View {
        Form {
            Section {
                ForEach(ramp.steps, id: \.trueCount) { step in
                    Stepper(value: units(at: step.trueCount), in: BetRamp.unitRange) {
                        LabeledContent {
                            Text(unitsText(step.units))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                        } label: {
                            Text(trueCountLabel(step.trueCount))
                                .monospacedDigit()
                        }
                    }
                }
                Button("Restore default", action: { ramp = .standard })
                    .disabled(ramp == .standard)
            } footer: {
                Text(
                    "The default ramp is a common teaching example, not a rule: the right ramp depends on your bankroll and how much risk you take. This app only trains the habit and never deals with money.",
                    comment: "Bet ramp footer"
                )
                .foregroundStyle(Palette.textSecondary)
            }
        }
        .navigationTitle(Text("Bet ramp", comment: "Bet ramp screen title"))
        .navigationBarTitleDisplayMode(.inline)
        .animation(Motion.standard, value: ramp)
    }

    private func units(at trueCount: Int) -> Binding<Int> {
        let index = trueCount - BetRamp.firstTrueCount
        return Binding {
            ramp.units[index]
        } set: { value in
            var units = ramp.units
            units[index] = value
            // Keep the ramp rising: earlier steps come down to a lowered step, later ones up to a raised one.
            for earlier in units.indices where earlier < index { units[earlier] = min(units[earlier], value) }
            ramp = BetRamp(units: units).normalized()
        }
    }

    private func trueCountLabel(_ trueCount: Int) -> String {
        let count = trueCount.formatted(.signedCount)
        if trueCount == BetRamp.firstTrueCount {
            return String(
                localized: "True count \(count) or less", comment: "Bet ramp row, e.g. 'True count +1 or less'")
        }
        if trueCount == ramp.lastTrueCount {
            return String(
                localized: "True count \(count) or more", comment: "Bet ramp row, e.g. 'True count +5 or more'")
        }
        return String(localized: "True count \(count)", comment: "Bet ramp row, e.g. 'True count +3'")
    }
}

/// "4 units", from the String Catalog's plural rules.
func unitsText(_ units: Int) -> String {
    String(localized: "\(units) units", comment: "A bet in betting units, e.g. '4 units' (plural rules)")
}

extension BetRamp {
    /// The spread in words, e.g. "1–8 units".
    var spreadDescription: String {
        let low = units.first ?? 1
        let high = units.last ?? 1
        return String(
            localized: "\(low)–\(high) units", comment: "Bet ramp spread in Settings, e.g. '1–8 units'")
    }
}

#Preview("Bet ramp") {
    @Previewable @State var ramp = BetRamp.standard
    NavigationStack {
        BetRampView(ramp: $ramp)
    }
}

#Preview("Bet ramp, custom, dark") {
    @Previewable @State var ramp = BetRamp(units: [1, 1, 3, 6, 12])
    NavigationStack {
        BetRampView(ramp: $ramp)
    }
    .preferredColorScheme(.dark)
}
