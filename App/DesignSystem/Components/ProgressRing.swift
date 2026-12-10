import SwiftUI

/// A progress ring: a `fill` track with an `accent` arc from the top, clockwise, with round ends. Content, such as a
/// percentage, goes in the middle. The ring fills the frame you give it; VoiceOver reads the progress as a percent.
public struct ProgressRing<Content: View>: View {
    let progress: Double
    let lineWidth: CGFloat
    let content: Content

    /// `progress` from 0 to 1. Changes animate when they happen inside an animation.
    public init(progress: Double, lineWidth: CGFloat = 10, @ViewBuilder content: () -> Content) {
        self.progress = progress
        self.lineWidth = lineWidth
        self.content = content()
    }

    public var body: some View {
        let clamped = min(max(progress, 0), 1)
        ZStack {
            Circle()
                .strokeBorder(Palette.fill, lineWidth: lineWidth)
            Circle()
                .inset(by: lineWidth / 2)
                .trim(from: 0, to: clamped)
                .stroke(Palette.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(clamped > 0 ? 1 : 0)
            content
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(clamped, format: .percent.precision(.fractionLength(0))))
    }
}

extension ProgressRing where Content == EmptyView {
    /// A ring without content.
    public init(progress: Double, lineWidth: CGFloat = 10) {
        self.init(progress: progress, lineWidth: lineWidth) { EmptyView() }
    }
}

#Preview("Progress rings") {
    HStack(spacing: Spacing.l) {
        ProgressRing(progress: 0.9) {
            Text(0.9, format: .percent)
                .textRole(.rowTitle)
                .monospacedDigit()
        }
        .frame(width: 96, height: 96)
        ProgressRing(progress: 0.35, lineWidth: 6)
            .frame(width: 44, height: 44)
        ProgressRing(progress: 0, lineWidth: 6)
            .frame(width: 44, height: 44)
    }
    .padding(Spacing.m)
    .foregroundStyle(Palette.textPrimary)
    .background(Palette.background)
}
