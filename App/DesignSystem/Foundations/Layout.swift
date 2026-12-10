import CoreGraphics

/// Spacing on a 4 pt base (docs/DESIGN.md, Spacing).
public nonisolated enum Spacing {
    /// 4 pt: icon to label inside chips, milestone segment gaps.
    public static let xxs: CGFloat = 4
    /// 8 pt: gaps between keys and answer buttons, between chips.
    public static let xs: CGFloat = 8
    /// 12 pt: inside rows and tiles, card to label.
    public static let s: CGFloat = 12
    /// 16 pt: screen side margin for containers, sheet padding.
    public static let m: CGFloat = 16
    /// 20 pt: screen side margin for text-led screens, large title inset.
    public static let l: CGFloat = 20
    /// 24 pt: between sections.
    public static let xl: CGFloat = 24
    /// 32 pt: above and below the board's card zones.
    public static let xxl: CGFloat = 32
}

/// Corner radii (docs/DESIGN.md, Corner radii). Always continuous:
/// `.rect(cornerRadius: Radius.l, style: .continuous)`.
public nonisolated enum Radius {
    /// 3 pt: strategy chart cells.
    public static let xs: CGFloat = 3
    /// 6 pt: badges, chips, legend tags, summary pills.
    public static let s: CGFloat = 6
    /// 12 pt: keypad keys, keypad display.
    public static let m: CGFloat = 12
    /// 14 pt: answer pad buttons, primary and secondary buttons, grouped containers.
    public static let l: CGFloat = 14

    /// Playing cards: 13 % of the card width.
    public static func card(width: CGFloat) -> CGFloat { width * 0.13 }
}

/// Minimum size of anything the user taps.
public nonisolated enum HitTarget {
    /// 44 × 44 pt, everywhere, including chips that act as buttons.
    public static let minimum: CGFloat = 44
}
