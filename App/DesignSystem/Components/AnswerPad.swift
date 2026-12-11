import SwiftUI

/// The answer pad of the strategy flashcards (docs/DESIGN.md, Answer pad): Hit and Stand on the first row, Double,
/// Split and Surrender on the second. All five are always shown, so the layout gives nothing away.
///
/// Feedback: a correct answer fills its button with `success`; a wrong one rings the chosen button in `error` and
/// the right one in `success`, and dims the rest. At accessibility text sizes Surrender gets a row of its own.
/// The pad plays no haptic; the drill screen does (``HapticEvent/correctAnswer``, ``HapticEvent/wrongAnswer``).
public struct AnswerPad: View {
    public nonisolated enum Answer: CaseIterable, Hashable, Sendable {
        case hit, stand, double, split, surrender

        /// The button label, also what VoiceOver reads.
        public var title: String {
            switch self {
            case .hit: String(localized: "Hit", bundle: #bundle, comment: "Answer button: take another card")
            case .stand: String(localized: "Stand", bundle: #bundle, comment: "Answer button: take no more cards")
            case .double:
                String(
                    localized: "Double", bundle: #bundle,
                    comment: "Answer button: double the bet and take exactly one more card")
            case .split:
                String(localized: "Split", bundle: #bundle, comment: "Answer button: split a pair into two hands")
            case .surrender:
                String(
                    localized: "Surrender", bundle: #bundle, comment: "Answer button: give up the hand and half the bet"
                )
            }
        }

        /// The SF Symbol; Double uses a "2×" glyph instead.
        var systemImage: String? {
            switch self {
            case .hit: "plus"
            case .stand: "hand.raised"
            case .double: nil
            case .split: "arrow.triangle.branch"
            case .surrender: "flag"
            }
        }
    }

    public nonisolated enum Feedback: Hashable, Sendable {
        /// Waiting for an answer.
        case none
        /// The answer was right.
        case correct(Answer)
        /// The answer was wrong; `correct` is the right play. `chosen` is `nil` when the time ran out.
        case wrong(chosen: Answer?, correct: Answer)
    }

    let feedback: Feedback
    let unavailable: Set<Answer>
    let onAnswer: (Answer) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale

    /// Buttons stop responding while feedback is shown. `unavailable` answers are greyed out: the table does not
    /// allow them for this hand.
    public init(feedback: Feedback = .none, unavailable: Set<Answer> = [], onAnswer: @escaping (Answer) -> Void) {
        self.feedback = feedback
        self.unavailable = unavailable
        self.onAnswer = onAnswer
    }

    public var body: some View {
        VStack(spacing: Spacing.xs) {
            HStack(spacing: Spacing.xs) {
                button(.hit, isLarge: true)
                button(.stand, isLarge: true)
            }
            if dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: Spacing.xs) {
                    button(.double, isLarge: false)
                    button(.split, isLarge: false)
                }
                button(.surrender, isLarge: false)
            } else {
                HStack(spacing: Spacing.xs) {
                    button(.double, isLarge: false)
                    button(.split, isLarge: false)
                    button(.surrender, isLarge: false)
                }
            }
        }
        .answerPanel(displayScale: displayScale)
        .disabled(feedback != .none)
        .animation(Motion.standard, value: feedback)
    }

    private func button(_ answer: Answer, isLarge: Bool) -> some View {
        Button {
            onAnswer(answer)
        } label: {
            AnswerLabel(answer: answer, isLarge: isLarge)
        }
        .buttonStyle(AnswerButtonStyle(state: state(of: answer), minHeight: isLarge ? 60 : 54))
        .accessibilityValue(spokenValue(of: state(of: answer)))
        .disabled(unavailable.contains(answer))
    }

    private func state(of answer: Answer) -> AnswerButtonStyle.State {
        if unavailable.contains(answer) { return .dimmed }
        return switch feedback {
        case .none: .idle
        case .correct(let chosen): chosen == answer ? .correctFilled : .idle
        case .wrong(let chosen, let correct):
            if answer == chosen {
                .wrongRing
            } else if answer == correct {
                .correctRing
            } else {
                .dimmed
            }
        }
    }
}

/// The two answers to an insurance offer, in the place of the answer pad and styled like it.
public struct InsurancePad: View {
    public nonisolated enum Feedback: Hashable, Sendable {
        case none
        /// The answer was right; `true` means taking insurance.
        case correct(Bool)
        /// The answer was wrong, or the time ran out; `correct` is the right one.
        case wrong(timedOut: Bool, correct: Bool)
    }

    let feedback: Feedback
    let onAnswer: (Bool) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale

    public init(feedback: Feedback = .none, onAnswer: @escaping (Bool) -> Void) {
        self.feedback = feedback
        self.onAnswer = onAnswer
    }

    public var body: some View {
        let layout =
            dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.xs)) : AnyLayout(HStackLayout(spacing: Spacing.xs))
        layout {
            button(takes: true)
            button(takes: false)
        }
        .answerPanel(displayScale: displayScale)
        .disabled(feedback != .none)
        .animation(Motion.standard, value: feedback)
    }

    private func button(takes: Bool) -> some View {
        Button {
            onAnswer(takes)
        } label: {
            Group {
                if takes {
                    Text("Take insurance", bundle: #bundle, comment: "Answer button: accept the insurance bet")
                } else {
                    Text("No insurance", bundle: #bundle, comment: "Answer button: decline the insurance bet")
                }
            }
            .font(.headline)
            .multilineTextAlignment(.center)
        }
        .buttonStyle(AnswerButtonStyle(state: state(takes: takes), minHeight: 60))
        .accessibilityValue(spokenValue(of: state(takes: takes)))
    }

    private func state(takes: Bool) -> AnswerButtonStyle.State {
        switch feedback {
        case .none: .idle
        case .correct(let right): takes == right ? .correctFilled : .idle
        case .wrong(let timedOut, let right):
            if takes == right {
                .correctRing
            } else {
                timedOut ? .dimmed : .wrongRing
            }
        }
    }
}

extension View {
    /// The fixed panel under the board that holds the answer buttons.
    fileprivate func answerPanel(displayScale: CGFloat) -> some View {
        padding(Spacing.s)
            .background(Palette.background, ignoresSafeAreaEdges: .bottom)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Palette.separator)
                    .frame(height: 1 / displayScale)
            }
    }
}

private func spokenValue(of state: AnswerButtonStyle.State) -> Text {
    switch state {
    case .correctFilled:
        Text(
            "Correct", bundle: #bundle,
            comment: "VoiceOver value of the tapped answer button when the answer was right")
    case .wrongRing:
        Text(
            "Wrong", bundle: #bundle,
            comment: "VoiceOver value of the tapped answer button when the answer was wrong")
    case .correctRing:
        Text(
            "Correct answer", bundle: #bundle,
            comment: "VoiceOver value of the answer button with the right play, after a wrong answer")
    case .idle, .dimmed: Text(verbatim: "")
    }
}

private struct AnswerLabel: View {
    let answer: AnswerPad.Answer
    let isLarge: Bool

    var body: some View {
        let layout = isLarge ? AnyLayout(HStackLayout(spacing: Spacing.xs)) : AnyLayout(VStackLayout(spacing: 2))
        layout {
            icon
            Text(answer.title)
        }
        .font(isLarge ? .headline : .subheadline.weight(.semibold))
        .multilineTextAlignment(.center)
    }

    @ViewBuilder private var icon: some View {
        if let systemImage = answer.systemImage {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
        } else {
            Text(verbatim: "2×")
                .accessibilityHidden(true)
        }
    }
}

private struct AnswerButtonStyle: ButtonStyle {
    nonisolated enum State {
        case idle, correctFilled, wrongRing, correctRing, dimmed
    }

    let state: State
    let minHeight: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.l, style: .continuous)
        configuration.label
            .foregroundStyle(state == .correctFilled ? Palette.onSuccess : Palette.textPrimary)
            .padding(.horizontal, Spacing.xxs)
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
}

#Preview("Waiting") {
    VStack(spacing: 0) {
        Spacer()
        AnswerPad { _ in }
    }
    .boardBackground()
}

#Preview("Correct") {
    VStack(spacing: 0) {
        Spacer()
        AnswerPad(feedback: .correct(.stand)) { _ in }
    }
    .boardBackground()
}

#Preview("Wrong, dark") {
    VStack(spacing: 0) {
        Spacer()
        AnswerPad(feedback: .wrong(chosen: .stand, correct: .double)) { _ in }
    }
    .boardBackground()
    .preferredColorScheme(.dark)
}

#Preview("Accessibility size") {
    VStack(spacing: 0) {
        Spacer()
        AnswerPad { _ in }
    }
    .boardBackground()
    .dynamicTypeSize(.accessibility3)
}

#Preview("Three-card hand") {
    VStack(spacing: 0) {
        Spacer()
        AnswerPad(unavailable: [.double, .split, .surrender]) { _ in }
    }
    .boardBackground()
}

#Preview("Insurance, wrong") {
    VStack(spacing: 0) {
        Spacer()
        InsurancePad(feedback: .wrong(timedOut: false, correct: true)) { _ in }
    }
    .boardBackground()
}
