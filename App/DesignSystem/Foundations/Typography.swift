import SwiftUI

/// Text roles of docs/DESIGN.md (Typography). Each is a Dynamic Type text style, so text scales up to AX5.
/// Screen titles are system navigation titles and are not restyled.
public nonisolated enum TextRole: CaseIterable, Sendable {
    /// "Session complete": `.title` bold.
    case summaryTitle
    /// Current chapter on the map: `.title2` bold.
    case currentChapterTitle
    /// Other chapter titles and sheet titles ("What's the running count?"): `.title3` semibold.
    case sheetTitle
    /// Row titles, button labels, "The right play is …": `.headline`.
    case rowTitle
    /// Body text.
    case body
    /// Rules in feedback: `.callout`.
    case callout
    /// Secondary lines ("You chose …", milestones): `.subheadline`.
    case secondary
    /// Drill subtitle, board labels, legends, hints: `.footnote`.
    case footnote
    /// Week strip day letters: `.caption`.
    case caption
    /// Count keypad keys: `.title2` medium.
    case keypadKey
    /// Stat values on the summary: `.title2` bold.
    case statValue

    public var font: Font {
        switch self {
        case .summaryTitle: .title.bold()
        case .currentChapterTitle: .title2.bold()
        case .sheetTitle: .title3.weight(.semibold)
        case .rowTitle: .headline
        case .body: .body
        case .callout: .callout
        case .secondary: .subheadline
        case .footnote: .footnote
        case .caption: .caption
        case .keypadKey: .title2.weight(.medium)
        case .statValue: .title2.bold()
        }
    }
}

/// Large numerals that scale with Dynamic Type relative to `.largeTitle` (docs/DESIGN.md, Typography).
public nonisolated enum NumeralStyle: Sendable {
    /// Chapter numerals on the map: 46 pt, light; the current chapter bold.
    case chapter(isCurrent: Bool)
    /// Accuracy on the session summary: 84 pt heavy.
    case accuracy
    /// Count keypad display: 44 pt bold.
    case keypadDisplay

    var size: CGFloat {
        switch self {
        case .chapter: 46
        case .accuracy: 84
        case .keypadDisplay: 44
        }
    }

    var weight: Font.Weight {
        switch self {
        case .chapter(let isCurrent): isCurrent ? .bold : .light
        case .accuracy: .heavy
        case .keypadDisplay: .bold
        }
    }
}

extension View {
    /// Sets the font of a text role.
    public func textRole(_ role: TextRole) -> some View {
        font(role.font)
    }

    /// Sets a large numeral font that scales with Dynamic Type, with monospaced digits.
    public func numeral(_ style: NumeralStyle) -> some View {
        modifier(NumeralModifier(style: style))
    }

    /// Font of strategy chart cells and legend letters: `.caption` semibold with monospaced digits, capped at
    /// `.xxxLarge` because the chart is a graphic.
    public func chartCellFont() -> some View {
        font(.caption.weight(.semibold)).monospacedDigit().dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

private struct NumeralModifier: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(style: NumeralStyle) {
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: .largeTitle)
        weight = style.weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight)).monospacedDigit()
    }
}

/// Formats a count with its sign and a real minus sign (U+2212): "+2", "−1", "0". Use it for every signed count,
/// e.g. `Text(runningCount, format: .signedCount)`.
public nonisolated struct SignedCountFormatStyle: FormatStyle {
    public init() {}

    public func format(_ value: Int) -> String {
        let digits = value.magnitude.formatted(.number.grouping(.never))
        if value > 0 { return "+" + digits }
        if value < 0 { return "\u{2212}" + digits }
        return digits
    }
}

extension FormatStyle where Self == SignedCountFormatStyle {
    /// "+2", "−1", "0".
    public static var signedCount: SignedCountFormatStyle { SignedCountFormatStyle() }
}

#Preview("Text roles") {
    ScrollView {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(verbatim: "Session complete").textRole(.summaryTitle)
            Text(verbatim: "Running Count").textRole(.currentChapterTitle)
            Text(verbatim: "What's the running count?").textRole(.sheetTitle)
            Text(verbatim: "The right play is Double").textRole(.rowTitle)
            Text(verbatim: "Double soft 17 against 3–6, otherwise hit.").textRole(.callout)
            Text(verbatim: "You chose Stand").textRole(.secondary).foregroundStyle(Palette.textSecondary)
            Text(verbatim: "Single cards, 0.9 s each").textRole(.footnote).foregroundStyle(Palette.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: Spacing.l) {
                Text(verbatim: "1").numeral(.chapter(isCurrent: false)).foregroundStyle(Palette.textSecondary)
                Text(verbatim: "2").numeral(.chapter(isCurrent: true)).foregroundStyle(Palette.accent)
                Text(verbatim: "90%").numeral(.accuracy)
            }
            HStack(spacing: Spacing.m) {
                ForEach([2, -1, 0, 12], id: \.self) { count in
                    Text(count, format: .signedCount).numeral(.keypadDisplay)
                }
            }
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .foregroundStyle(Palette.textPrimary)
    .background(Palette.background)
}
