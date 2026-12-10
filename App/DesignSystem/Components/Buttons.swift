import SwiftUI

/// Primary button (docs/DESIGN.md, Buttons): ink fill (`textPrimary`) with a `background` label, `.headline`, at
/// least 50 pt tall, full width. Disabled at 35 % opacity. For Continue, OK, Practice.
public struct PrimaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        FilledButton(configuration: configuration, fill: Palette.textPrimary, label: Palette.background)
    }
}

/// Secondary button: `fill` with a `textPrimary` label, the same size as the primary button. For Review and
/// "Practice these mistakes".
public struct SecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        FilledButton(configuration: configuration, fill: Palette.fill, label: Palette.textPrimary)
    }
}

/// Link button: `accent` text with at least a 44 pt hit area. For "Take the test to skip" and "Review" on the map.
public struct TextLinkButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Palette.accent)
            .frame(minWidth: HitTarget.minimum, minHeight: HitTarget.minimum)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    /// Ink fill, full width: Continue, OK, Practice.
    public static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    /// Gray fill, full width: Review, "Practice these mistakes".
    public static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

extension ButtonStyle where Self == TextLinkButtonStyle {
    /// Accent text: "Take the test to skip", "Review".
    public static var textLink: TextLinkButtonStyle { TextLinkButtonStyle() }
}

private struct FilledButton: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let configuration: ButtonStyleConfiguration
    let fill: Color
    let label: Color

    var body: some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(label)
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.s)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(fill, in: .rect(cornerRadius: Radius.l, style: .continuous))
            .contentShape(.rect(cornerRadius: Radius.l, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.35)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(Motion.standard, value: configuration.isPressed)
    }
}

/// A 44 pt glass circle button for the board's top bar (close, pause) and other icon-only controls over content.
public struct GlassIconButton: View {
    let title: Text
    let systemImage: String
    let action: () -> Void

    /// `title` is what VoiceOver reads; only the symbol is shown.
    public init(_ title: Text, systemImage: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Label {
                title
            } icon: {
                Image(systemName: systemImage)
                    .font(.body.weight(.semibold))
                    .frame(width: 24, height: 24)
            }
            .labelStyle(.iconOnly)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .frame(minWidth: HitTarget.minimum, minHeight: HitTarget.minimum)
    }
}

#Preview("Buttons") {
    VStack(spacing: Spacing.s) {
        Button {
        } label: {
            Text(verbatim: "Continue")
        }
        .buttonStyle(.primary)
        Button {
        } label: {
            Label {
                Text(verbatim: "Review")
            } icon: {
                Image(systemName: "list.bullet")
            }
        }
        .buttonStyle(.secondary)
        Button {
        } label: {
            Text(verbatim: "OK")
        }
        .buttonStyle(.primary)
        .disabled(true)
        Button {
        } label: {
            Text(verbatim: "Take the test to skip")
        }
        .buttonStyle(.textLink)
        HStack {
            GlassIconButton(Text(verbatim: "Close"), systemImage: "xmark") {}
            Spacer()
            GlassIconButton(Text(verbatim: "Pause"), systemImage: "pause.fill") {}
        }
    }
    .padding(Spacing.m)
    .background(Palette.background)
}
