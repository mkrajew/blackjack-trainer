import DesignSystem
import SwiftUI

/// An answer button for multiple choice drills (rules quiz, card values, the hidden card group), styled like the
/// answer pad's keys: `key` fill and `separator` stroke while waiting; after an answer the right choice gets a
/// `success` ring (filled when it was the one tapped), a wrong tap an `error` ring, and the rest dim.
struct ChoiceButtonStyle: ButtonStyle {
    enum State {
        case idle, correctFilled, wrongRing, correctRing, dimmed
    }

    let state: State
    var minHeight: CGFloat = 54

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.l, style: .continuous)
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(state == .correctFilled ? Palette.onSuccess : Palette.textPrimary)
            .padding(.horizontal, Spacing.s)
            .padding(.vertical, Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .background(state == .correctFilled ? Palette.success : Palette.key, in: shape)
            .overlay {
                switch state {
                case .idle, .dimmed: shape.strokeBorder(Palette.separator, lineWidth: 1)
                case .correctFilled: EmptyView()
                case .wrongRing: shape.strokeBorder(Palette.error, lineWidth: 3)
                case .correctRing: shape.strokeBorder(Palette.success, lineWidth: 3)
                }
            }
            .contentShape(shape)
            .opacity(state == .dimmed ? 0.4 : 1)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(Motion.standard, value: configuration.isPressed)
    }

    /// The state of `choice` after `given` was answered and `right` is right; `.idle` before an answer.
    static func state<Choice: Equatable>(of choice: Choice, given: Choice?, right: Choice?, answered: Bool) -> State {
        guard answered, let right else { return .idle }
        if choice == right { return given == right ? .correctFilled : .correctRing }
        return choice == given ? .wrongRing : .dimmed
    }

    /// What VoiceOver adds to a choice after the answer.
    static func accessibilityValue(_ state: State) -> Text {
        switch state {
        case .correctFilled: Text("Correct", comment: "VoiceOver value of the tapped choice when it was right")
        case .wrongRing: Text("Wrong", comment: "VoiceOver value of the tapped choice when it was wrong")
        case .correctRing: Text("Correct answer", comment: "VoiceOver value of the right choice after a wrong answer")
        case .idle, .dimmed: Text(verbatim: "")
        }
    }
}

/// The panel under the board that holds the choices, like the answer pad's.
struct ChoicePanel<Content: View>: View {
    @ViewBuilder let content: () -> Content

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        VStack(spacing: Spacing.xs) {
            content()
        }
        .padding(Spacing.s)
        .background(Palette.background, ignoresSafeAreaEdges: .bottom)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Palette.separator)
                .frame(height: 1 / displayScale)
        }
    }
}
