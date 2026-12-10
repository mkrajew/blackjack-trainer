import SwiftUI

/// Animations of docs/DESIGN.md (Motion). Springs everywhere except the answer timer, which is linear because it
/// shows time. With Reduce Motion on, use ``animation(_:reduceMotion:)`` and the Reduce Motion variants of the
/// transitions: things cross-fade in place instead of moving.
public nonisolated enum Motion {
    /// Default UI state change.
    public static let standard = Animation.spring(duration: 0.35, bounce: 0.15)
    /// A card dealt in a flashcard hand. Cards of one hand follow each other by ``dealStagger``.
    public static let deal = Animation.spring(duration: 0.42, bounce: 0.2)
    /// Delay between the cards of one dealt hand, in seconds. None with Reduce Motion.
    public static let dealStagger = 0.08
    /// The next card of the running count drill.
    public static let countCard = Animation.spring(duration: 0.34, bounce: 0.15)
    /// The feedback panel rising above the answer pad.
    public static let feedbackPanel = Animation.spring(duration: 0.42, bounce: 0.12)
    /// The correct-answer frame on the board fading out. Kept with Reduce Motion: it does not move.
    public static let correctFlash = Animation.easeOut(duration: 0.7)
    /// A toast coming down from above.
    public static let toast = Animation.spring(duration: 0.45, bounce: 0.25)
    /// How long a toast stays.
    public static let toastDuration = Duration.seconds(1.8)
    /// A playing card turning over: the first half, up to edge-on.
    public static let flipHalf = Animation.easeIn(duration: 0.15)
    /// A playing card turning over: the second half, landing face up or down.
    public static let flipLand = Animation.spring(duration: 0.3, bounce: 0.15)
    /// Reduce Motion: cross-fade in place.
    public static let reduced = Animation.easeInOut(duration: 0.25)

    /// The answer timer: linear over the answer time. Kept with Reduce Motion.
    public static func timer(seconds: Double) -> Animation {
        .linear(duration: seconds)
    }

    /// `animation`, or the Reduce Motion cross-fade.
    public static func animation(_ animation: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? reduced : animation
    }
}

extension AnyTransition {
    /// A card dealt into a hand: in from 46 pt above, turned −8°. With Reduce Motion, a fade.
    public static func deal(reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .modifier(
            active: CardMotion(offset: CGSize(width: 0, height: -46), degrees: -8, opacity: 0),
            identity: .identity
        )
    }

    /// The running count drill: the new card comes in from the right (+20 % of its width, 7°) and the previous card
    /// leaves to the left (−170 %, −10°). With Reduce Motion, a fade.
    public static func countCard(width: CGFloat, reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .modifier(
                active: CardMotion(offset: CGSize(width: width * 0.2, height: 0), degrees: 7, opacity: 0),
                identity: .identity
            ),
            removal: .modifier(
                active: CardMotion(offset: CGSize(width: -width * 1.7, height: 0), degrees: -10, opacity: 0),
                identity: .identity
            )
        )
    }

    /// A toast: down from above. With Reduce Motion, a fade.
    public static func toast(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity)
    }

    /// The feedback panel: up 24 pt and fade in. With Reduce Motion, a fade.
    public static func feedbackPanel(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .offset(y: 24).combined(with: .opacity)
    }
}

/// Offset, rotation and opacity of a card on its way in or out.
private struct CardMotion: ViewModifier {
    static let identity = CardMotion(offset: .zero, degrees: 0, opacity: 1)

    let offset: CGSize
    let degrees: Double
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(degrees))
            .offset(offset)
            .opacity(opacity)
    }
}
