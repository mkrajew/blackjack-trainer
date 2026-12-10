import SwiftUI

/// The events that play a haptic (docs/DESIGN.md, Haptics). Plain taps on buttons and tabs get nothing beyond the
/// system's own feedback.
public nonisolated enum HapticEvent: CaseIterable, Sendable {
    /// A correct flashcard answer.
    case correctAnswer
    /// A wrong answer, flashcard or count.
    case wrongAnswer
    /// The answer timer ran out.
    case timerExpired
    /// The cards stop for a count check.
    case countCheck
    /// A count keypad key.
    case keypadKey
    /// A correct count.
    case correctCount
    /// The difficulty went up or down (the session summary appears).
    case difficultyChanged
    /// A milestone completed.
    case milestoneCompleted
    /// An exam passed.
    case examPassed
    /// An exam ended with "Not yet".
    case examNotYet

    public var feedback: SensoryFeedback {
        switch self {
        case .correctAnswer: .impact(weight: .light)
        case .wrongAnswer: .error
        case .timerExpired: .warning
        case .countCheck: .impact(flexibility: .soft)
        case .keypadKey: .selection
        case .correctCount: .success
        case .difficultyChanged: .levelChange
        case .milestoneCompleted: .success
        case .examPassed: .success
        case .examNotYet: .warning
        }
    }
}

extension EnvironmentValues {
    /// Whether the app plays haptics. The app sets it from Settings at its root; on by default.
    @Entry public var hapticsEnabled: Bool = true
}

extension View {
    /// Plays the haptic of `event` whenever `trigger` changes, unless haptics are off in Settings.
    public func haptic<Trigger: Equatable>(_ event: HapticEvent, trigger: Trigger) -> some View {
        modifier(HapticModifier(event: event, trigger: trigger, condition: nil))
    }

    /// Plays the haptic of `event` when `trigger` changes and `condition` holds for the old and new value, unless
    /// haptics are off in Settings.
    public func haptic<Trigger: Equatable>(
        _ event: HapticEvent,
        trigger: Trigger,
        condition: @escaping (_ oldValue: Trigger, _ newValue: Trigger) -> Bool
    ) -> some View {
        modifier(HapticModifier(event: event, trigger: trigger, condition: condition))
    }
}

private struct HapticModifier<Trigger: Equatable>: ViewModifier {
    @Environment(\.hapticsEnabled) private var hapticsEnabled

    let event: HapticEvent
    let trigger: Trigger
    let condition: ((Trigger, Trigger) -> Bool)?

    func body(content: Content) -> some View {
        content.sensoryFeedback(trigger: trigger) { oldValue, newValue in
            guard hapticsEnabled, condition?(oldValue, newValue) ?? true else { return nil }
            return event.feedback
        }
    }
}
