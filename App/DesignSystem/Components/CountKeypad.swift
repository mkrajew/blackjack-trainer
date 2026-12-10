import SwiftUI

/// What the user has typed on the count keypad: a sign and up to three digits.
public nonisolated struct CountEntry: Hashable, Sendable {
    /// Most digits a count can have.
    public static let maxDigits = 3

    public private(set) var digits = ""
    public private(set) var isNegative = false

    public init() {}

    /// The typed count, or `nil` before the first digit.
    public var value: Int? {
        guard let number = Int(digits) else { return nil }
        return isNegative ? -number : number
    }

    public var isEmpty: Bool { digits.isEmpty }

    /// Adds a digit at the end; a leading zero is replaced.
    public mutating func append(_ digit: Int) {
        guard (0...9).contains(digit) else { return }
        if digits == "0" { digits = "" }
        guard digits.count < Self.maxDigits else { return }
        digits += String(digit)
    }

    public mutating func toggleSign() {
        isNegative.toggle()
    }

    public mutating func setNegative(_ negative: Bool) {
        isNegative = negative
    }

    /// Removes the last digit; with no digits left, removes the minus sign.
    public mutating func deleteBackward() {
        if digits.isEmpty {
            isNegative = false
        } else {
            digits.removeLast()
        }
    }

    public mutating func clear() {
        self = CountEntry()
    }
}

/// The numeric keypad of the count check (docs/DESIGN.md, Count check sheet and keypad): a display, a 3 × 4 grid
/// (1–9, then +/−, 0 and delete) and OK, which stays disabled until a digit is entered.
///
/// A hardware keyboard works too: digits, `-` and `+` for the sign, delete, return. Each key plays the
/// ``HapticEvent/keypadKey`` haptic. The sheet title ("What's the running count?") belongs to the screen.
public struct CountKeypad: View {
    @Binding var entry: CountEntry
    let onSubmit: (Int) -> Void

    @FocusState private var isFocused: Bool
    @State private var keyPresses = 0

    public init(entry: Binding<CountEntry>, onSubmit: @escaping (Int) -> Void) {
        _entry = entry
        self.onSubmit = onSubmit
    }

    public var body: some View {
        VStack(spacing: Spacing.m) {
            CountKeypadDisplay(entry: entry)
            Grid(horizontalSpacing: Spacing.xs, verticalSpacing: Spacing.xs) {
                ForEach(0..<3) { row in
                    GridRow {
                        ForEach(1...3, id: \.self) { column in
                            digitKey(row * 3 + column)
                        }
                    }
                }
                GridRow {
                    key(
                        Text(verbatim: "+/\u{2212}"),
                        accessibilityLabel: Text(
                            "Change sign", bundle: #bundle,
                            comment: "Count keypad key that switches the count between plus and minus")
                    ) {
                        entry.toggleSign()
                    }
                    digitKey(0)
                    key(
                        Image(systemName: "delete.left"),
                        accessibilityLabel: Text(
                            "Delete", bundle: #bundle, comment: "Count keypad key that deletes the last digit")
                    ) {
                        entry.deleteBackward()
                    }
                }
            }
            Button(action: submit) {
                Text("OK", bundle: #bundle, comment: "Count keypad button that submits the count")
            }
            .buttonStyle(.primary)
            .disabled(entry.isEmpty)
        }
        .haptic(.keypadKey, trigger: keyPresses)
        .focusable(interactions: .edit)
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onKeyPress(phases: .down, action: handleKeyPress)
    }

    private func digitKey(_ digit: Int) -> some View {
        key(Text(digit, format: .number), accessibilityLabel: nil) {
            entry.append(digit)
        }
    }

    private func key(
        _ label: some View,
        accessibilityLabel: Text?,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            keyPresses += 1
            action()
        } label: {
            label
        }
        .buttonStyle(KeypadKeyStyle())
        .modifier(OptionalAccessibilityLabel(label: accessibilityLabel))
    }

    private func submit() {
        guard let value = entry.value else { return }
        onSubmit(value)
    }

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .delete {
            keyPresses += 1
            entry.deleteBackward()
            return .handled
        }
        if press.key == .return {
            submit()
            return .handled
        }
        switch press.characters {
        case "-", "\u{2212}":
            keyPresses += 1
            entry.setNegative(true)
        case "+":
            keyPresses += 1
            entry.setNegative(false)
        default:
            guard let digit = Int(press.characters), (0...9).contains(digit) else { return .ignored }
            keyPresses += 1
            entry.append(digit)
        }
        return .handled
    }
}

/// The keypad display: 72 pt tall with a 2 pt underline; an empty entry shows a gray "0".
struct CountKeypadDisplay: View {
    let entry: CountEntry

    var body: some View {
        HStack(spacing: 0) {
            if entry.isNegative {
                Text(verbatim: "\u{2212}")
            }
            if entry.isEmpty {
                Text(verbatim: "0").foregroundStyle(Palette.textSecondary)
            } else {
                Text(verbatim: entry.digits)
            }
        }
        .numeral(.keypadDisplay)
        .foregroundStyle(Palette.textPrimary)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .frame(maxWidth: .infinity, minHeight: 72)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Palette.textPrimary).frame(height: 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text("Your answer", bundle: #bundle, comment: "VoiceOver label of the count keypad display")
        )
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: Text {
        guard let value = entry.value else {
            return Text(
                "Empty", bundle: #bundle, comment: "VoiceOver value of the count keypad display before a digit is typed"
            )
        }
        return Text(value, format: .signedCount)
    }
}

private struct KeypadKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textRole(.keypadKey)
            .monospacedDigit()
            .foregroundStyle(Palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                configuration.isPressed ? Palette.fill : Palette.surface,
                in: .rect(cornerRadius: Radius.m, style: .continuous)
            )
            .contentShape(.rect(cornerRadius: Radius.m, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(Motion.standard, value: configuration.isPressed)
    }
}

private struct OptionalAccessibilityLabel: ViewModifier {
    let label: Text?

    func body(content: Content) -> some View {
        if let label {
            content.accessibilityLabel(label)
        } else {
            content
        }
    }
}

#Preview("Count check") {
    @Previewable @State var entry = CountEntry()
    VStack(spacing: Spacing.l) {
        Text(verbatim: "What's the running count?")
            .textRole(.sheetTitle)
            .foregroundStyle(Palette.textPrimary)
        CountKeypad(entry: $entry) { _ in }
    }
    .padding(Spacing.m)
    .background(Palette.background)
}

#Preview("Typed −3, dark") {
    @Previewable @State var entry: CountEntry = {
        var entry = CountEntry()
        entry.toggleSign()
        entry.append(3)
        return entry
    }()
    CountKeypad(entry: $entry) { _ in }
        .padding(Spacing.m)
        .background(Palette.background)
        .preferredColorScheme(.dark)
}
