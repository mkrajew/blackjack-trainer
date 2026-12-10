import SwiftUI

/// A strategy chart action as a tinted tag: the chart legend ("D double, else hit") and the "You" / "Right" pills of
/// the session summary. Each action has its own muted tint; the letter is always shown, so color is never the only
/// cue (docs/DESIGN.md, Actions).
public struct ActionTag: View {
    public nonisolated enum Action: CaseIterable, Hashable, Sendable {
        case hit, stand, double, doubleElseStand, split, surrender

        /// The chart letter: H, S, D, Ds, P, R. Not localized: charts everywhere use these letters.
        public var letter: String {
            switch self {
            case .hit: "H"
            case .stand: "S"
            case .double: "D"
            case .doubleElseStand: "Ds"
            case .split: "P"
            case .surrender: "R"
            }
        }

        /// What the letter means, for the chart legend.
        public var meaning: String {
            switch self {
            case .hit:
                String(localized: "hit", bundle: #bundle, comment: "Strategy chart legend: what the letter H means")
            case .stand:
                String(localized: "stand", bundle: #bundle, comment: "Strategy chart legend: what the letter S means")
            case .double:
                String(
                    localized: "double, else hit", bundle: #bundle,
                    comment: "Strategy chart legend: what the letter D means (double if allowed, otherwise hit)")
            case .doubleElseStand:
                String(
                    localized: "double, else stand", bundle: #bundle,
                    comment: "Strategy chart legend: what the letters Ds mean (double if allowed, otherwise stand)")
            case .split:
                String(localized: "split", bundle: #bundle, comment: "Strategy chart legend: what the letter P means")
            case .surrender:
                String(
                    localized: "surrender", bundle: #bundle, comment: "Strategy chart legend: what the letter R means")
            }
        }

        var fill: Color {
            switch self {
            case .hit: Palette.hit
            case .stand: Palette.stand
            case .double, .doubleElseStand: Palette.double
            case .split: Palette.split
            case .surrender: Palette.surrender
            }
        }

        var text: Color {
            switch self {
            case .hit: Palette.onHit
            case .stand: Palette.onStand
            case .double, .doubleElseStand: Palette.onDouble
            case .split: Palette.onSplit
            case .surrender: Palette.onSurrender
            }
        }
    }

    let action: Action
    let label: Text?

    /// The letter alone, or the letter followed by `label` (e.g. "Stand" in a summary pill).
    public init(_ action: Action, label: Text? = nil) {
        self.action = action
        self.label = label
    }

    /// The letter followed by its meaning, for the chart legend.
    public static func legend(_ action: Action) -> ActionTag {
        ActionTag(action, label: Text(action.meaning))
    }

    public var body: some View {
        HStack(spacing: Spacing.xxs) {
            Text(verbatim: action.letter)
                .fontWeight(.bold)
            if let label {
                label
            }
        }
        .chartCellFont()
        .foregroundStyle(action.text)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(action.fill, in: .rect(cornerRadius: Radius.s, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? Text(action.meaning))
    }
}

#Preview("Legend") {
    VStack(alignment: .leading, spacing: Spacing.xs) {
        ForEach(ActionTag.Action.allCases, id: \.self) { action in
            ActionTag.legend(action)
        }
        HStack(spacing: Spacing.xs) {
            ActionTag(.stand, label: Text(verbatim: "Stand"))
            ActionTag(.double, label: Text(verbatim: "Double"))
        }
    }
    .padding(Spacing.m)
    .background(Palette.background)
}

#Preview("Legend, dark") {
    HStack(spacing: Spacing.xs) {
        ForEach(ActionTag.Action.allCases, id: \.self) { action in
            ActionTag(action)
        }
    }
    .padding(Spacing.m)
    .background(Palette.background)
    .preferredColorScheme(.dark)
}
