import DesignSystem
import SwiftUI

/// A bet or a win as a short stack of chips with its value in units, so a beginner sees what is at stake (the
/// introduction). Chips of 5 and 1 units, at most a handful drawn; the number beside the stack is exact. Units only:
/// the app never deals with money.
struct ChipStack: View {
    let units: Int
    /// A win: the chips are ringed in the accent colour and the number has a plus.
    var isWin = false
    var size: CGFloat = 26

    /// The value of each chip from the bottom: fives first, then ones, capped so a big bet stays a small picture.
    private var chips: [Int] {
        let fives = Array(repeating: 5, count: min(units / 5, 4))
        let ones = Array(repeating: 1, count: min(units % 5 + (units / 5 > 4 ? 4 : 0), 4))
        return fives + ones
    }

    private var step: CGFloat { size * 0.18 }

    private var format: IntegerFormatStyle<Int> {
        isWin ? IntegerFormatStyle<Int>().sign(strategy: .always()) : IntegerFormatStyle<Int>()
    }

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ZStack(alignment: .bottom) {
                ForEach(Array(chips.enumerated()), id: \.offset) { index, value in
                    ChipDisc(value: value, isWin: isWin)
                        .frame(width: size, height: size)
                        .offset(y: -CGFloat(index) * step)
                }
            }
            .frame(width: size, height: size + CGFloat(max(chips.count - 1, 0)) * step, alignment: .bottom)
            Text(units, format: format)
                .textRole(.footnote)
                .monospacedDigit()
                .foregroundStyle(Palette.onBoard)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            isWin
                ? Text("You win \(unitsText(units))", comment: "VoiceOver: the chips won in a round")
                : Text("Your bet: \(unitsText(units))", comment: "VoiceOver: the bet so far"))
    }
}

/// One round chip: light for 1 unit, amber for 5, with a dashed edge like a casino chip.
private struct ChipDisc: View {
    let value: Int
    let isWin: Bool

    var body: some View {
        ZStack {
            Circle().fill(value == 1 ? Palette.cardFace : Palette.cardBack)
            Circle()
                .strokeBorder(
                    value == 1 ? Palette.cardBack : Palette.cardFace,
                    style: StrokeStyle(lineWidth: 2.5, dash: [3, 3])
                )
                .padding(2)
        }
        .overlay {
            Circle().strokeBorder(isWin ? Palette.accent : Palette.cardEdge, lineWidth: isWin ? 2 : 0.5)
        }
        .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
    }
}

#Preview("Bets and wins") {
    VStack(alignment: .leading, spacing: Spacing.m) {
        ChipStack(units: 1)
        ChipStack(units: 2)
        ChipStack(units: 7)
        ChipStack(units: 13)
        ChipStack(units: 3, isWin: true)
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .boardBackground()
}
