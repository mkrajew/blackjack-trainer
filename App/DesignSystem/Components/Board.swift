import SwiftUI

/// The surface of every drill, replacing green felt (docs/DESIGN.md, Board): a radial gradient from `boardCenter`
/// to `board` with a faint 24 pt grid. Use it full screen, under the safe areas: `.boardBackground()`.
public struct BoardBackground: View {
    public init() {}

    public var body: some View {
        EllipticalGradient(
            colors: [Palette.boardCenter, Palette.board],
            center: UnitPoint(x: 0.5, y: 0.4),
            startRadiusFraction: 0,
            endRadiusFraction: 0.74
        )
        .overlay {
            BoardGrid(spacing: 24).stroke(Palette.boardGrid, lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

extension View {
    /// Puts the drill board behind this view, under the safe areas.
    public func boardBackground() -> some View {
        background { BoardBackground().ignoresSafeArea() }
    }

    /// A 5 pt `success` frame around the board that fades out over 0.7 s whenever `trigger` changes: the flash after
    /// a correct flashcard answer. It does not move, so it stays with Reduce Motion.
    public func correctFlash<Trigger: Equatable>(trigger: Trigger) -> some View {
        overlay {
            Rectangle()
                .strokeBorder(Palette.success, lineWidth: 5)
                .keyframeAnimator(initialValue: 0.0, trigger: trigger) { frame, opacity in
                    frame.opacity(opacity)
                } keyframes: { _ in
                    MoveKeyframe(1.0)
                    LinearKeyframe(0.0, duration: 0.7, timingCurve: .easeOut)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// Grid lines every `spacing` points, on the last point of each cell as in the mockup.
private nonisolated struct BoardGrid: Shape {
    let spacing: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var x = rect.minX + spacing - 0.5
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
            x += spacing
        }
        var y = rect.minY + spacing - 0.5
        while y < rect.maxY {
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
            y += spacing
        }
        return path
    }
}

/// The top bar of a drill board: a glass close button, a centered title and subtitle, and a glass pause button.
public struct BoardTopBar: View {
    let title: Text
    let subtitle: Text?
    let isPaused: Bool
    let onClose: () -> Void
    let onPauseToggle: (() -> Void)?

    /// Leave out `onPauseToggle` for a drill that cannot pause (an exam).
    public init(
        title: Text,
        subtitle: Text? = nil,
        isPaused: Bool = false,
        onClose: @escaping () -> Void,
        onPauseToggle: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.isPaused = isPaused
        self.onClose = onClose
        self.onPauseToggle = onPauseToggle
    }

    public var body: some View {
        HStack(spacing: Spacing.s) {
            GlassIconButton(
                Text("Close", bundle: #bundle, comment: "Drill board button that ends the drill"), systemImage: "xmark",
                action: onClose)
            VStack(spacing: 2) {
                title
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.onBoard)
                if let subtitle {
                    subtitle
                        .textRole(.footnote)
                        .foregroundStyle(Palette.onBoardSecondary)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if let onPauseToggle {
                GlassIconButton(
                    isPaused
                        ? Text("Resume", bundle: #bundle, comment: "Drill board button that continues a paused drill")
                        : Text("Pause", bundle: #bundle, comment: "Drill board button that pauses the drill"),
                    systemImage: isPaused ? "play.fill" : "pause.fill",
                    action: onPauseToggle
                )
            } else {
                Color.clear.frame(width: HitTarget.minimum, height: HitTarget.minimum)
            }
        }
        .padding(.horizontal, Spacing.m)
    }
}

/// The answer timer under the board's top bar: a 4 pt track with an `onBoard` fill that shrinks linearly.
///
/// Drive it with an animation: set `remaining` to 1, then `withAnimation(Motion.timer(seconds: 8)) { remaining = 0 }`.
public struct AnswerTimerBar: View {
    let remaining: Double

    /// `remaining` is the share of the answer time left, from 1 down to 0.
    public init(remaining: Double) {
        self.remaining = remaining
    }

    public var body: some View {
        Capsule()
            .fill(Palette.timerTrack)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(Palette.onBoard)
                        .frame(width: proxy.size.width * min(max(remaining, 0), 1))
                }
            }
            .frame(height: 4)
            .accessibilityElement()
            .accessibilityLabel(Text("Time left", bundle: #bundle, comment: "VoiceOver label of the answer timer bar"))
            .accessibilityValue(Text(min(max(remaining, 0), 1), format: .percent.precision(.fractionLength(0))))
    }
}

/// A zone label on the board: "Dealer", "You".
public struct BoardZoneLabel: View {
    let text: Text

    public init(_ text: Text) {
        self.text = text
    }

    public var body: some View {
        text
            .textRole(.footnote)
            .foregroundStyle(Palette.onBoardSecondary)
    }
}

#Preview("Board") {
    VStack(spacing: Spacing.m) {
        BoardTopBar(
            title: Text(verbatim: "Basic Strategy"),
            subtitle: Text(verbatim: "Soft hands, 8 s per answer"),
            onClose: {},
            onPauseToggle: {}
        )
        AnswerTimerBar(remaining: 0.6)
            .padding(.horizontal, Spacing.m)
        Spacer()
        BoardZoneLabel(Text(verbatim: "Dealer"))
        HStack(spacing: 10) {
            PlayingCardView(.five, of: .clubs, width: PlayingCardView.Width.dealer)
            PlayingCardView(.queen, of: .spades, isFaceUp: false, width: PlayingCardView.Width.dealer)
        }
        Spacer()
        HStack(spacing: 10) {
            PlayingCardView(.ace, of: .hearts)
            PlayingCardView(.six, of: .diamonds)
        }
        Text(verbatim: "Soft 17").textRole(.rowTitle).foregroundStyle(Palette.onBoard)
        BoardZoneLabel(Text(verbatim: "You"))
        Spacer()
    }
    .boardBackground()
}

#Preview("Board, dark") {
    BoardBackground()
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
}
