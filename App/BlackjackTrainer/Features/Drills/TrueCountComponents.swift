import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

// Pieces shared by the chapter 3 drills: the shoe and discard tray, the decks remaining choices, the chip picker,
// the keypad panel, the true count calculation and the bet ramp table.

/// The shoe and the discard tray side by side, as stacks of amber card backs seen edge-on (docs/DESIGN.md,
/// Playing card back). With marks, the tray has a line at every deck.
struct ShoeTrayView: View {
    let tray: TrayState
    var showsMarks = false

    var body: some View {
        HStack(alignment: .bottom, spacing: Spacing.xl) {
            column(
                Text("Shoe", comment: "Label under the shoe in the chapter 3 drills"),
                fraction: Double(tray.cardsRemaining) / Double(tray.totalCards),
                marks: false)
            column(
                Text("Discard tray", comment: "Label under the discard tray in the chapter 3 drills"),
                fraction: Double(tray.cardsDealt) / Double(tray.totalCards),
                marks: showsMarks)
        }
        .frame(minHeight: 110, idealHeight: 190, maxHeight: 190)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(
                "Discard tray: \(Double(tray.cardsDealt) / Double(tray.totalCards), format: .percent.precision(.fractionLength(0))) of a \(tray.decks)-deck shoe",
                comment: "VoiceOver label of the shoe and discard tray, e.g. 'Discard tray: 42 % of a 6-deck shoe'"))
    }

    private func column(_ label: Text, fraction: Double, marks: Bool) -> some View {
        VStack(spacing: Spacing.xs) {
            CardEdgeStack(fraction: fraction, marks: marks ? tray.decks : 0)
                .frame(width: 76)
            label
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
        }
    }
}

/// A box filled from the bottom with card backs seen edge-on; `marks` decks get a line each.
private struct CardEdgeStack: View {
    let fraction: Double
    let marks: Int

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.s, style: .continuous)
        GeometryReader { proxy in
            let height = proxy.size.height
            ZStack(alignment: .bottom) {
                Palette.cardBack
                    .overlay {
                        Canvas { context, size in
                            var y: CGFloat = 1.5
                            while y < size.height {
                                context.fill(
                                    Path(CGRect(x: 0, y: y, width: size.width, height: 0.75)),
                                    with: .color(Palette.cardFace.opacity(0.55)))
                                y += 3
                            }
                        }
                    }
                    .frame(height: height * min(max(fraction, 0), 1))
                if marks > 0 {
                    ForEach(1..<marks, id: \.self) { deck in
                        Rectangle()
                            .fill(Palette.onBoard.opacity(0.7))
                            .frame(height: 1)
                            .overlay(alignment: .trailing) {
                                Text(deck, format: .number)
                                    .textRole(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.onBoardSecondary)
                                    .offset(x: 16)
                            }
                            .offset(y: -height * Double(deck) / Double(marks))
                    }
                }
            }
            .frame(width: proxy.size.width, height: height, alignment: .bottom)
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(Palette.onBoardSecondary.opacity(0.5), lineWidth: 1) }
    }
}

/// A labelled value on the board, e.g. "Running count +5".
struct BoardValue: View {
    let label: Text
    let value: String

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            label
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
            Text(value)
                .font(.largeTitle.bold())
                .monospacedDigit()
                .foregroundStyle(Palette.onBoard)
                .contentTransition(.numericText())
        }
        .accessibilityElement(children: .combine)
    }
}

/// Decks remaining in half-deck steps, four to a row.
struct DecksChoiceGrid: View {
    let decks: Int
    /// The answer given and the right one, once answered.
    var answered: (given: Double?, right: Double)?
    let onAnswer: (Double) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.xs), count: 4), spacing: Spacing.xs)
        {
            ForEach(DecksRemainingDrill.choices(decks: decks), id: \.self) { choice in
                let state = ChoiceButtonStyle.state(
                    of: choice, given: answered?.given, right: answered?.right, answered: answered != nil)
                Button {
                    onAnswer(choice)
                } label: {
                    Text(formattedDecks(choice))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
                .buttonStyle(ChoiceButtonStyle(state: state, minHeight: 48))
                .disabled(answered != nil)
                .accessibilityLabel(Text(decksText(choice)))
                .accessibilityValue(ChoiceButtonStyle.accessibilityValue(state))
            }
        }
    }
}

/// The keypad under the board, with a fresh entry for every question.
struct KeypadPanel: View {
    let onSubmit: (Int) -> Void

    @State private var entry = CountEntry()

    var body: some View {
        ChoicePanel {
            CountKeypad(entry: $entry, onSubmit: onSubmit)
        }
    }
}

/// Chips of 1 and 5 units, the bet so far, Clear and Bet. Units only: the app never deals with money.
struct ChipPicker: View {
    let onBet: (Int) -> Void

    @State private var units = 0

    private static let chips = [1, 5]

    var body: some View {
        ChoicePanel {
            VStack(spacing: Spacing.s) {
                Text(unitsText(units))
                    .font(.title.bold())
                    .monospacedDigit()
                    .foregroundStyle(units == 0 ? Palette.textSecondary : Palette.textPrimary)
                    .contentTransition(.numericText())
                    .accessibilityLabel(Text("Your bet: \(unitsText(units))", comment: "VoiceOver: the bet so far"))
                HStack(spacing: Spacing.m) {
                    ForEach(Self.chips, id: \.self) { chip in
                        Button {
                            withAnimation(Motion.standard) { units = min(units + chip, BetRamp.unitRange.upperBound) }
                        } label: {
                            Chip(units: chip)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            Text("Add \(unitsText(chip))", comment: "VoiceOver: a chip button, e.g. 'Add 5 units'"))
                    }
                    Button {
                        withAnimation(Motion.standard) { units = 0 }
                    } label: {
                        Text("Clear", comment: "Chip picker: remove the bet")
                    }
                    .buttonStyle(.secondary)
                    .frame(maxWidth: 110)
                    .disabled(units == 0)
                }
                Button {
                    onBet(units)
                } label: {
                    Text("Bet", comment: "Chip picker: place the bet")
                }
                .buttonStyle(.primary)
                .disabled(units == 0)
                .opacity(units == 0 ? 0.35 : 1)
            }
        }
        .haptic(.keypadKey, trigger: units)
    }
}

/// A round chip with its value in units.
private struct Chip: View {
    let units: Int

    var body: some View {
        ZStack {
            Circle().fill(units == 1 ? Palette.cardFace : Palette.cardBack)
            Circle()
                .strokeBorder(
                    units == 1 ? Palette.cardBack : Palette.cardFace,
                    style: StrokeStyle(lineWidth: 5, dash: [6, 6])
                )
                .padding(3)
            Text(units, format: .number)
                .font(.title3.bold())
                .monospacedDigit()
                .foregroundStyle(Palette.suitBlack)
        }
        .frame(width: 60, height: 60)
        .overlay { Circle().strokeBorder(Palette.cardEdge, lineWidth: 0.5) }
        .contentShape(.circle)
    }
}

/// The calculation: running count ÷ decks = exact value, rounded down to the true count, and the bet.
struct CalculationView: View {
    let calculation: TrueCountCalculation

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(
                "\(formattedCount(calculation.runningCount)) ÷ \(formattedDecks(calculation.decksRemaining)) = \(formattedExact(calculation.exact))",
                comment: "True count calculation, e.g. '+5 ÷ 2.5 = +2.00'"
            )
            .font(.title3.weight(.semibold))
            .monospacedDigit()
            Text(
                "Round down: true count \(calculation.trueCount.formatted(.signedCount))",
                comment: "True count calculation, second line, e.g. 'Round down: true count +2'")
            if let bet = calculation.bet {
                Text(
                    "Your ramp at \(calculation.trueCount.formatted(.signedCount)): \(unitsText(bet))",
                    comment: "True count calculation, third line, e.g. 'Your ramp at +2: 2 units'")
            }
        }
        .textRole(.callout)
        .foregroundStyle(Palette.textPrimary)
        .accessibilityElement(children: .combine)
    }
}

/// The bet ramp as a row of true counts over units; `highlight` rings one true count's step.
struct RampTable: View {
    let ramp: BetRamp
    var highlight: Int?
    var onBoard = false

    var body: some View {
        HStack(spacing: Spacing.xxs) {
            ForEach(ramp.steps, id: \.trueCount) { step in
                let isOn = highlight.map { stepIndex($0) == step.trueCount } ?? false
                VStack(spacing: 2) {
                    Text(label(step.trueCount))
                        .textRole(.caption)
                        .foregroundStyle(onBoard ? Palette.onBoardSecondary : Palette.textSecondary)
                    Text(step.units, format: .number)
                        .font(.headline)
                        .foregroundStyle(onBoard ? Palette.onBoard : Palette.textPrimary)
                }
                .monospacedDigit()
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    isOn ? Palette.accentSoft : Color.clear, in: .rect(cornerRadius: Radius.s, style: .continuous)
                )
                .overlay {
                    if isOn {
                        RoundedRectangle(cornerRadius: Radius.s, style: .continuous)
                            .strokeBorder(Palette.textPrimary, lineWidth: 2)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(
                    Text(
                        "\(label(step.trueCount)): \(unitsText(step.units))",
                        comment: "VoiceOver: one bet ramp step, e.g. '+3: 4 units'"))
            }
        }
    }

    /// The step a true count falls on.
    private func stepIndex(_ trueCount: Int) -> Int {
        min(max(trueCount, BetRamp.firstTrueCount), ramp.lastTrueCount)
    }

    private func label(_ trueCount: Int) -> String {
        let count = trueCount.formatted(.signedCount)
        if trueCount == BetRamp.firstTrueCount {
            return String(localized: "≤\(count)", comment: "Bet ramp table: this true count or less, e.g. '≤+1'")
        }
        if trueCount == ramp.lastTrueCount {
            return String(localized: "\(count)+", comment: "Bet ramp table: this true count or more, e.g. '+5+'")
        }
        return count
    }
}

/// Decks in half-deck steps as a number, e.g. "2.5".
func formattedDecks(_ decks: Double) -> String {
    decks.formatted(.number.precision(.fractionLength(0...1)))
}

/// "2.5 decks", or "1 deck".
func decksText(_ decks: Double) -> String {
    decks == 1
        ? String(localized: "1 deck", comment: "Decks remaining: exactly one deck")
        : String(localized: "\(formattedDecks(decks)) decks", comment: "Decks remaining, e.g. '2.5 decks'")
}

/// An exact true count with two decimals and a sign, e.g. "+2.33".
func formattedExact(_ value: Double) -> String {
    let number = abs(value).formatted(.number.precision(.fractionLength(2)))
    return value < 0 ? "−\(number)" : value > 0 ? "+\(number)" : number
}

#Preview("Shoe and tray") {
    VStack(spacing: Spacing.xl) {
        ShoeTrayView(tray: TrayState(decks: 6, cardsRemaining: 140), showsMarks: true)
        ShoeTrayView(tray: TrayState(decks: 6, cardsRemaining: 230))
        BoardValue(label: Text(verbatim: "Running count"), value: "+5")
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .boardBackground()
}

#Preview("Answer panels") {
    ScrollView {
        VStack(spacing: Spacing.l) {
            DecksChoiceGrid(decks: 6, answered: (2, 2.5), onAnswer: { _ in })
            ChipPicker(onBet: { _ in })
            CalculationView(
                calculation: TrueCountCalculation(runningCount: -2, decksRemaining: 4, ramp: .standard))
            RampTable(ramp: .standard, highlight: 3)
        }
        .padding()
    }
}
