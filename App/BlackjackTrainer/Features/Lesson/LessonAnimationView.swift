import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// Cards that arrive one by one, from the start each time the card comes on screen, with a replay button.
struct LessonAnimationView: View {
    let animation: LessonAnimation
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0
    @State private var run = 0

    private struct Playback: Equatable {
        var isActive: Bool
        var run: Int
    }

    var body: some View {
        VStack(spacing: Spacing.xs) {
            LessonTable {
                switch animation.kind {
                case .deal: deal
                case .countAlong: countAlong
                }
            }
            Button {
                run += 1
            } label: {
                Label("Play again", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(.textLink)
        }
        .task(id: Playback(isActive: isActive, run: run)) {
            shown = 0
            guard isActive else { return }
            let pause: Duration = animation.kind == .deal ? .milliseconds(500) : .milliseconds(1200)
            while shown < animation.cards.count {
                do { try await Task.sleep(for: pause) } catch { return }
                let spring = animation.kind == .deal ? Motion.deal : Motion.countCard
                withAnimation(Motion.animation(spring, reduceMotion: reduceMotion)) { shown += 1 }
            }
        }
    }

    /// Cards go in turn to the player and the dealer; the dealer's second card stays face down.
    private var deal: some View {
        VStack(spacing: Spacing.s) {
            BoardZoneLabel(Text("Dealer"))
            hand(positions: [1, 3], faceDown: 3)
            BoardZoneLabel(Text("You"))
            hand(positions: [0, 2], faceDown: nil)
        }
    }

    private func hand(positions: [Int], faceDown: Int?) -> some View {
        HStack(spacing: Spacing.xs) {
            ForEach(positions.filter { $0 < animation.cards.count }, id: \.self) { position in
                slot(position, isFaceUp: position != faceDown, width: LessonPlayingCard.width)
            }
        }
    }

    private var countAlong: some View {
        var counter = Counter(system: .hiLo, decks: 1)
        counter.count(animation.cards.prefix(shown))
        return VStack(spacing: Spacing.m) {
            HStack(spacing: Spacing.xs) {
                ForEach(animation.cards.indices, id: \.self) { position in
                    VStack(spacing: Spacing.xxs) {
                        slot(position, isFaceUp: true, width: LessonPlayingCard.smallWidth)
                        Text(Int(CountingSystem.hiLo.tag(for: animation.cards[position].rank)), format: .signedCount)
                            .textRole(.rowTitle)
                            .monospacedDigit()
                            .opacity(position < shown ? 1 : 0)
                            .accessibilityHidden(position >= shown)
                    }
                }
            }
            Text("Running count: \(Int(counter.runningCount).formatted(.signedCount))")
                .textRole(.sheetTitle)
                .monospacedDigit()
        }
    }

    /// Keeps the card's place free until it has arrived, so nothing shifts.
    private func slot(_ position: Int, isFaceUp: Bool, width: CGFloat) -> some View {
        ZStack {
            if position < shown {
                LessonPlayingCard(card: animation.cards[position], isFaceUp: isFaceUp, width: width)
                    .transition(.deal(reduceMotion: reduceMotion))
            }
        }
        .frame(width: width, height: width * 1.4)
    }
}
