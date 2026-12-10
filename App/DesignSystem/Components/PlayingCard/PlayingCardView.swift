import SwiftUI

/// A playing card, drawn in SwiftUI so it scales and animates (docs/DESIGN.md, Playing card).
///
/// The face has the rank in SF Pro Rounded and a small suit at the top left, and one large suit at the bottom right.
/// The back is amber with white dots and is used only for face-down cards. Changing `isFaceUp` turns the card over;
/// with Reduce Motion the sides cross-fade instead. VoiceOver reads "Ace of spades" or "Face-down card".
///
/// The card keeps its size at every Dynamic Type size. It has its own rank and suit so DesignSystem stays
/// independent of the game engine; the app maps engine cards to it.
public struct PlayingCardView: View {
    /// Card widths from docs/DESIGN.md. The height is always 1.4 × the width.
    public nonisolated enum Width {
        /// The review strip after a wrong count.
        public static let review: CGFloat = 44
        /// The dealer's cards.
        public static let dealer: CGFloat = 88
        /// The player's cards.
        public static let player: CGFloat = 100
        /// The single card of the running count drill.
        public static let countDrill: CGFloat = 156
    }

    public nonisolated enum Rank: Int, CaseIterable, Hashable, Sendable {
        case two = 2, three, four, five, six, seven, eight, nine, ten, jack, queen, king, ace

        /// The index printed on the card: "A", "2" … "10", "J", "Q", "K". Not localized.
        public var symbol: String {
            switch self {
            case .ace: "A"
            case .jack: "J"
            case .queen: "Q"
            case .king: "K"
            default: String(rawValue)
            }
        }

        /// The rank's name for VoiceOver.
        public var name: String {
            switch self {
            case .two: String(localized: "Two", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .three: String(localized: "Three", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .four: String(localized: "Four", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .five: String(localized: "Five", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .six: String(localized: "Six", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .seven: String(localized: "Seven", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .eight: String(localized: "Eight", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .nine: String(localized: "Nine", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .ten: String(localized: "Ten", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .jack: String(localized: "Jack", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .queen: String(localized: "Queen", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .king: String(localized: "King", bundle: #bundle, comment: "Card rank for VoiceOver")
            case .ace: String(localized: "Ace", bundle: #bundle, comment: "Card rank for VoiceOver")
            }
        }
    }

    public nonisolated enum Suit: CaseIterable, Hashable, Sendable {
        case clubs, diamonds, hearts, spades

        /// Hearts and diamonds are drawn in `suitRed`, spades and clubs in `suitBlack`.
        public var isRed: Bool { self == .hearts || self == .diamonds }

        /// The suit's name for VoiceOver, as it follows a rank ("Ace of spades").
        public var name: String {
            switch self {
            case .clubs: String(localized: "clubs", bundle: #bundle, comment: "Card suit for VoiceOver")
            case .diamonds: String(localized: "diamonds", bundle: #bundle, comment: "Card suit for VoiceOver")
            case .hearts: String(localized: "hearts", bundle: #bundle, comment: "Card suit for VoiceOver")
            case .spades: String(localized: "spades", bundle: #bundle, comment: "Card suit for VoiceOver")
            }
        }
    }

    public let rank: Rank
    public let suit: Suit
    public let isFaceUp: Bool
    public let width: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsFace: Bool
    @State private var turn: Double = 0

    /// A card, e.g. `PlayingCardView(.ace, of: .spades, width: PlayingCardView.Width.dealer)`.
    public init(_ rank: Rank, of suit: Suit, isFaceUp: Bool = true, width: CGFloat = Width.player) {
        self.rank = rank
        self.suit = suit
        self.isFaceUp = isFaceUp
        self.width = width
        _showsFace = State(initialValue: isFaceUp)
    }

    public var body: some View {
        ZStack {
            if showsFace {
                PlayingCardFace(rank: rank, suit: suit, width: width)
            } else {
                PlayingCardBack(width: width)
            }
        }
        .rotation3DEffect(.degrees(turn), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
        .onChange(of: isFaceUp) { _, faceUp in
            turnOver(toFaceUp: faceUp)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
    }

    private var accessibilityName: String {
        guard isFaceUp else { return PlayingCardBack.accessibilityName }
        return String(
            localized: "\(rank.name) of \(suit.name)", bundle: #bundle,
            comment: "VoiceOver name of a playing card: the rank, then the suit, e.g. Ace of spades")
    }

    /// Turns edge-on, switches sides, then lands; with Reduce Motion, cross-fades in place.
    private func turnOver(toFaceUp faceUp: Bool) {
        guard !reduceMotion else {
            withAnimation(Motion.reduced) { showsFace = faceUp }
            return
        }
        let direction: Double = faceUp ? 1 : -1
        withAnimation(Motion.flipHalf) {
            turn = 90 * direction
        } completion: {
            showsFace = faceUp
            turn = -90 * direction
            withAnimation(Motion.flipLand) { turn = 0 }
        }
    }
}

/// The face of a card: white with a thin edge and a soft shadow.
struct PlayingCardFace: View {
    let rank: PlayingCardView.Rank
    let suit: PlayingCardView.Suit
    let width: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card(width: width), style: .continuous)
        shape
            .fill(Palette.cardFace)
            .strokeBorder(Palette.cardEdge, lineWidth: 0.5)
            .cardShadow()
            .overlay(alignment: .topLeading) {
                VStack(spacing: 0) {
                    Text(verbatim: rank.symbol)
                        .font(.system(size: width * 0.36, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .fixedSize()
                    SuitShape(suit)
                        .frame(width: width * 0.2, height: width * 0.2)
                }
                .padding(.leading, width * 0.09)
                .padding(.top, width * 0.08)
            }
            .overlay(alignment: .bottomTrailing) {
                SuitShape(suit)
                    .frame(width: width * 0.42, height: width * 0.42)
                    .padding(width * 0.1)
            }
            .foregroundStyle(suit.isRed ? Palette.suitRed : Palette.suitBlack)
            .frame(width: width, height: width * 1.4)
    }
}

/// The back of a card: amber with white dots inside a white border. Only for face-down cards (the dealer's hole
/// card, the shoe, the discard tray).
public struct PlayingCardBack: View {
    static var accessibilityName: String {
        String(
            localized: "Face-down card", bundle: #bundle, comment: "VoiceOver name of a playing card lying face down")
    }

    public let width: CGFloat

    public init(width: CGFloat = PlayingCardView.Width.player) {
        self.width = width
    }

    public var body: some View {
        let radius = Radius.card(width: width)
        let border: CGFloat = 5
        let inner = RoundedRectangle(cornerRadius: max(radius - border, 1), style: .continuous)
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Palette.cardFace)
            .strokeBorder(Palette.cardEdge, lineWidth: 0.5)
            .cardShadow()
            .overlay {
                inner
                    .fill(Palette.cardBack)
                    .overlay {
                        DotGrid(spacing: 11, radius: 2).fill(.white.opacity(0.55))
                    }
                    .clipShape(inner)
                    .padding(border)
            }
            .frame(width: width, height: width * 1.4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.accessibilityName)
    }
}

extension View {
    /// Card shadow: black 20 %, 2 pt down. DESIGN.md's "radius 7" is the mockup's CSS blur, which is about twice a
    /// SwiftUI shadow radius.
    fileprivate func cardShadow() -> some View {
        shadow(color: .black.opacity(0.2), radius: 3.5, y: 2)
    }
}

/// Dots on a square grid, centered in the rect.
private nonisolated struct DotGrid: Shape {
    let spacing: CGFloat
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let startX = rect.midX - (rect.width / 2 / spacing).rounded(.down) * spacing
        let startY = rect.midY - (rect.height / 2 / spacing).rounded(.down) * spacing
        var y = startY
        while y <= rect.maxY {
            var x = startX
            while x <= rect.maxX {
                path.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                x += spacing
            }
            y += spacing
        }
        return path
    }
}

#Preview("Hand and hole card") {
    HStack(spacing: 10) {
        PlayingCardView(.ace, of: .spades, width: PlayingCardView.Width.dealer)
        PlayingCardView(.king, of: .hearts, isFaceUp: false, width: PlayingCardView.Width.dealer)
        PlayingCardView(.ten, of: .diamonds)
        PlayingCardView(.seven, of: .clubs)
    }
    .padding(Spacing.xl)
    .background(Palette.board)
}

#Preview("Sizes, dark") {
    HStack(alignment: .bottom, spacing: 10) {
        PlayingCardView(.four, of: .clubs, width: PlayingCardView.Width.review)
        PlayingCardView(.queen, of: .hearts, width: PlayingCardView.Width.dealer)
        PlayingCardView(.nine, of: .spades, width: PlayingCardView.Width.player)
        PlayingCardView(.ace, of: .diamonds, width: PlayingCardView.Width.countDrill)
    }
    .padding(Spacing.m)
    .background(Palette.board)
    .preferredColorScheme(.dark)
}

#Preview("Turn over") {
    @Previewable @State var isFaceUp = false
    VStack(spacing: Spacing.xl) {
        PlayingCardView(.six, of: .hearts, isFaceUp: isFaceUp, width: PlayingCardView.Width.countDrill)
        Button(isFaceUp ? "Turn face down" : "Turn face up") { isFaceUp.toggle() }
            .buttonStyle(.primary)
    }
    .padding(Spacing.xl)
    .background(Palette.board)
}
