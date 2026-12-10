import SwiftUI

/// A suit symbol drawn as a shape (docs/DESIGN.md: custom shapes, not emoji or text). Drawn in a 24 × 24 box and
/// scaled to fit the frame, centered.
public nonisolated struct SuitShape: Shape {
    public let suit: PlayingCardView.Suit

    public init(_ suit: PlayingCardView.Suit) {
        self.suit = suit
    }

    public func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let scale = side / 24
        let transform = CGAffineTransform(
            translationX: rect.midX - side / 2,
            y: rect.midY - side / 2
        )
        .scaledBy(x: scale, y: scale)
        return unitPath.applying(transform)
    }

    /// The symbol in a 24 × 24 box.
    private var unitPath: Path {
        switch suit {
        case .hearts: Self.heart
        case .diamonds: Self.diamond
        case .spades: Self.spade
        case .clubs: Self.club
        }
    }

    private static let heart = Path { path in
        path.move(to: point(12, 21.2))
        path.addCurve(to: point(2.5, 8.6), control1: point(6.3, 16.6), control2: point(2.5, 13.2))
        path.addCurve(to: point(7.6, 3.3), control1: point(2.5, 5.6), control2: point(4.8, 3.3))
        path.addCurve(to: point(12, 5.8), control1: point(9.4, 3.3), control2: point(11, 4.3))
        path.addCurve(to: point(16.4, 3.3), control1: point(13, 4.3), control2: point(14.6, 3.3))
        path.addCurve(to: point(21.5, 8.6), control1: point(19.2, 3.3), control2: point(21.5, 5.6))
        path.addCurve(to: point(12, 21.2), control1: point(21.5, 13.2), control2: point(17.7, 16.6))
        path.closeSubpath()
    }

    private static let diamond = Path { path in
        path.move(to: point(12, 1.8))
        path.addLine(to: point(20, 12))
        path.addLine(to: point(12, 22.2))
        path.addLine(to: point(4, 12))
        path.closeSubpath()
    }

    private static let spade = Path { path in
        path.move(to: point(12, 1.8))
        path.addCurve(to: point(3, 13.9), control1: point(9.4, 5.4), control2: point(3, 9.4))
        path.addCurve(to: point(7.4, 18.4), control1: point(3, 16.5), control2: point(5, 18.4))
        path.addCurve(to: point(10.9, 16.8), control1: point(8.9, 18.4), control2: point(10.1, 17.8))
        path.addCurve(to: point(8.3, 22), control1: point(10.6, 18.8), control2: point(9.8, 20.4))
        path.addLine(to: point(15.7, 22))
        path.addCurve(to: point(13.1, 16.8), control1: point(14.2, 20.4), control2: point(13.4, 18.8))
        path.addCurve(to: point(16.6, 18.4), control1: point(13.9, 17.8), control2: point(15.1, 18.4))
        path.addCurve(to: point(21, 13.9), control1: point(19, 18.4), control2: point(21, 16.5))
        path.addCurve(to: point(12, 1.8), control1: point(21, 9.4), control2: point(14.6, 5.4))
        path.closeSubpath()
    }

    /// Three lobes and a flared stem, joined into one outline.
    private static let club: Path = {
        let radius: CGFloat = 4.6
        func lobe(_ x: CGFloat, _ y: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
        }
        let stem = Path { path in
            path.move(to: point(10.9, 12))
            path.addLine(to: point(10.9, 17))
            path.addCurve(to: point(8.4, 22), control1: point(10.6, 18.9), control2: point(9.8, 20.4))
            path.addLine(to: point(15.6, 22))
            path.addCurve(to: point(13.1, 17), control1: point(14.2, 20.4), control2: point(13.4, 18.9))
            path.addLine(to: point(13.1, 12))
            path.closeSubpath()
        }
        let center = Path(ellipseIn: CGRect(x: 9.5, y: 9.5, width: 5, height: 5))
        return lobe(12, 6.8).union(lobe(7.6, 13.8)).union(lobe(16.4, 13.8)).union(center).union(stem)
    }()
}

/// A point in the 24 × 24 drawing box.
private nonisolated func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: x, y: y)
}

#Preview("Suits") {
    HStack(spacing: Spacing.m) {
        ForEach(PlayingCardView.Suit.allCases, id: \.self) { suit in
            SuitShape(suit)
                .fill(suit.isRed ? Palette.suitRed : Palette.suitBlack)
                .frame(width: 56, height: 56)
        }
    }
    .padding(Spacing.m)
    .background(Palette.cardFace)
}
