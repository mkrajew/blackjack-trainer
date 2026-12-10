import SwiftUI

/// A short message that drops in from the top and leaves by itself after 1.8 s, such as "Correct, +2" after a count
/// check (docs/DESIGN.md: a glass capsule).
public nonisolated struct ToastMessage: Identifiable, Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        /// A `success` checkmark.
        case success
        /// An `error` cross.
        case error
    }

    public let id = UUID()
    /// Already localized text; VoiceOver announces it.
    public let text: String
    public let kind: Kind

    public init(_ text: String, kind: Kind = .success) {
        self.text = text
        self.kind = kind
    }
}

/// The capsule a toast shows.
public struct ToastView: View {
    let message: ToastMessage

    public init(_ message: ToastMessage) {
        self.message = message
    }

    public var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: message.kind == .success ? "checkmark" : "xmark")
                .foregroundStyle(message.kind == .success ? Palette.success : Palette.error)
                .accessibilityHidden(true)
            Text(message.text)
                .foregroundStyle(Palette.textPrimary)
        }
        .textRole(.rowTitle)
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.s)
        .frame(minHeight: HitTarget.minimum)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Shows `message` as a toast at the top, then clears it after ``Motion/toastDuration``.
    public func toast(_ message: Binding<ToastMessage?>) -> some View {
        modifier(ToastModifier(message: message))
    }
}

private struct ToastModifier: ViewModifier {
    @Binding var message: ToastMessage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let message {
                    ToastView(message)
                        .padding(.top, Spacing.xs)
                        .transition(.toast(reduceMotion: reduceMotion))
                        .id(message.id)
                }
            }
            .animation(Motion.animation(Motion.toast, reduceMotion: reduceMotion), value: message)
            .task(id: message?.id) {
                guard let shown = message else { return }
                AccessibilityNotification.Announcement(shown.text).post()
                try? await Task.sleep(for: Motion.toastDuration)
                if message?.id == shown.id { message = nil }
            }
    }
}

#Preview("Toast") {
    @Previewable @State var message: ToastMessage? = ToastMessage("Correct, +2")
    VStack {
        Button {
            message = ToastMessage("Correct, +2")
        } label: {
            Text(verbatim: "Show toast")
        }
        .buttonStyle(.primary)
    }
    .padding(Spacing.m)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .boardBackground()
    .toast($message)
}
