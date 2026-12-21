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
    static func chipValues(_ units: Int) -> [Int] {
        let fives = Array(repeating: 5, count: min(units / 5, 4))
        let ones = Array(repeating: 1, count: min(units % 5 + (units / 5 > 4 ? 4 : 0), 4))
        return fives + ones
    }

    private var chips: [Int] { Self.chipValues(units) }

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
struct ChipDisc: View {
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

/// The chips on one hand of the user's spot, and what happens to them (the introduction):
/// - they slide in from below when the bet is placed (also for the second hand of a split);
/// - a double puts a second stack of the same size beside the first, and only then does it move on top of it, so it
///   is clear that the same amount is added, not that the bet doubled by itself;
/// - at the end a won hand gets the chips it won beside its own, from the dealer's side; a lost hand's chips slide up
///   to the dealer and fade away (half of them after a surrender).
struct HandBetChips: View {
    /// The bet of the hand in units.
    let bet: Int
    /// The second bet of a double is down.
    let isDoubled: Bool
    /// Units won (positive) or lost (negative) once the hand is settled.
    let net: Double?
    var size: CGFloat = 22
    /// 1 is the normal speed; the bigger, the slower every move of the chips.
    var pace = 1.0
    /// Milliseconds between the settled table and the dealer taking lost chips.
    var sweepDelay = 900

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var entered = false
    @State private var merged = true
    @State private var swept = false

    private struct Placed: Identifiable {
        /// Position in the whole pile, from the bottom: stable while the stacks move.
        let id: Int
        let group: Int
        let indexInGroup: Int
        let value: Int
    }

    private var groups: [Int] { isDoubled ? [bet, bet] : [bet] }
    private var wager: Int { groups.reduce(0, +) }
    private var isLoss: Bool { (net ?? 0) < 0 }
    /// Units the dealer takes: all of them, or half after a surrender.
    private var lostUnits: Int { net.map { $0 < 0 ? Int((-$0).rounded(.up)) : 0 } ?? 0 }
    /// What the number beside the pile says: the bet, the doubled bet once the stacks join, what is left once the
    /// dealer has taken some.
    private var shownUnits: Int {
        if swept { return max(wager - lostUnits, 0) }
        return merged ? wager : bet
    }
    private var step: CGFloat { size * 0.18 }
    private var animation: Animation {
        Motion.animation(Motion.standard, reduceMotion: reduceMotion).speed(1 / pace)
    }

    private var placed: [Placed] {
        var result: [Placed] = []
        for (group, units) in groups.enumerated() {
            for (index, value) in ChipStack.chipValues(units).enumerated() {
                result.append(Placed(id: result.count, group: group, indexInGroup: index, value: value))
            }
        }
        return result
    }

    /// How many chips, from the top of the pile, the dealer takes: all of them, or half after a surrender.
    private var lostChips: Int {
        guard let net, net < 0, wager > 0 else { return 0 }
        let share = min(-net / Double(wager), 1)
        return Int((Double(placed.count) * share).rounded(.up))
    }

    var body: some View {
        HStack(spacing: Spacing.xs) {
            pile
            Text(shownUnits, format: .number)
                .textRole(.footnote)
                .monospacedDigit()
                .foregroundStyle(Palette.onBoard)
                .contentTransition(.numericText())
                .opacity(shownUnits == 0 ? 0 : 1)
            if let net, net > 0 {
                Image(systemName: "plus")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.onBoardSecondary)
                    .accessibilityHidden(true)
                ChipStack(units: Int(net.rounded(.down)), isWin: true, size: size)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .offset(y: entered ? 0 : 36)
        .opacity(entered ? 1 : 0)
        .animation(animation, value: isDoubled)
        .animation(animation, value: merged)
        .animation(animation, value: net)
        .animation(animation, value: shownUnits)
        .onAppear { withAnimation(animation) { entered = true } }
        .onChange(of: isDoubled) { _, doubled in
            guard doubled else { return }
            merged = false
            Task {
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 200 : Int(650 * pace)))
                withAnimation(animation) { merged = true }
            }
        }
        .onChange(of: isLoss) { _, lost in
            guard lost else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(sweepDelay))
                withAnimation(.easeIn(duration: reduceMotion ? 0.2 : 0.7 * pace)) { swept = true }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Your bet: \(unitsText(wager))", comment: "VoiceOver: the bet so far"))
    }

    private var pile: some View {
        let chips = placed
        let firstLost = chips.count - lostChips
        let spreadWidth = size * 1.3 * CGFloat(max(groups.count - 1, 0)) + size
        return ZStack(alignment: .bottomLeading) {
            ForEach(chips) { chip in
                let isTaken = chip.id >= firstLost && lostChips > 0
                ChipDisc(value: chip.value, isWin: false)
                    .frame(width: size, height: size)
                    .offset(
                        x: merged ? 0 : CGFloat(chip.group) * size * 1.3,
                        y: (merged ? -CGFloat(chip.id) : -CGFloat(chip.indexInGroup)) * step
                            - (isTaken && swept && !reduceMotion ? 340 : 0)
                    )
                    .opacity(isTaken && swept ? 0 : 1)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(
            width: merged ? size : spreadWidth,
            height: size + CGFloat(max(chips.count - 1, 0)) * step,
            alignment: .bottomLeading)
    }
}

private struct HandBetChipsDemo: View {
    @State private var doubled = false
    @State private var net: Double?

    var body: some View {
        VStack(spacing: Spacing.l) {
            HandBetChips(bet: 2, isDoubled: doubled, net: net)
            HStack {
                Button("Double") { doubled = true }
                Button("Win") { net = doubled ? 4 : 2 }
                Button("Lose") { net = doubled ? -4 : -2 }
                Button("Reset") {
                    doubled = false
                    net = nil
                }
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .boardBackground()
    }
}

#Preview("Chips on a hand") {
    HandBetChipsDemo()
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
