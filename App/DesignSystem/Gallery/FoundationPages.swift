import SwiftUI

/// Every color token with its light and dark value side by side.
struct ColorsPage: View {
    var body: some View {
        List {
            ForEach(Palette.groups, id: \.title) { group in
                Section {
                    ForEach(group.tokens) { token in
                        ColorRow(token: token)
                    }
                } header: {
                    Text(verbatim: group.title)
                }
            }
        }
        .navigationTitle(Text(verbatim: "Colors"))
    }
}

private struct ColorRow: View {
    let token: Palette.Token

    var body: some View {
        HStack(spacing: Spacing.s) {
            HStack(spacing: 0) {
                swatch.environment(\.colorScheme, .light)
                swatch.environment(\.colorScheme, .dark)
            }
            .clipShape(.rect(cornerRadius: Radius.s, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.s, style: .continuous)
                    .strokeBorder(Color.gray.opacity(0.4), lineWidth: 0.5)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: token.name)
                    .font(.body.monospaced().weight(.semibold))
                Text(verbatim: token.use)
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The token over the screen background of the same scheme, so translucent tokens look as they do in the app.
    private var swatch: some View {
        Rectangle()
            .fill(Palette.background)
            .overlay { Rectangle().fill(token.color) }
            .frame(width: 30, height: 40)
    }
}

/// Text roles, numerals and signed counts, with a text size menu.
struct TypographyPage: View {
    var body: some View {
        List {
            Section {
                ForEach(TextRole.allCases, id: \.self) { role in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: sample(for: role))
                            .textRole(role)
                        Text(verbatim: "\(role)")
                            .font(.caption.monospaced())
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
            } header: {
                Text(verbatim: "Text roles")
            }
            Section {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.l) {
                    Text(verbatim: "1").numeral(.chapter(isCurrent: false)).foregroundStyle(Palette.textSecondary)
                    Text(verbatim: "2").numeral(.chapter(isCurrent: true)).foregroundStyle(Palette.accent)
                    Text(verbatim: "3").numeral(.chapter(isCurrent: false)).foregroundStyle(Palette.textSecondary)
                }
                Text(0.9, format: .percent).numeral(.accuracy)
                HStack(spacing: Spacing.l) {
                    ForEach([2, -1, 0, -12], id: \.self) { count in
                        Text(count, format: .signedCount).numeral(.keypadDisplay)
                    }
                }
                HStack(spacing: Spacing.xs) {
                    ForEach(ActionTag.Action.allCases, id: \.self) { action in
                        ActionTag(action)
                    }
                }
            } header: {
                Text(verbatim: "Numerals, counts, chart letters")
            } footer: {
                Text(verbatim: "Numerals scale relative to Large Title; chart letters stop at xxx Large.")
            }
        }
        .foregroundStyle(Palette.textPrimary)
        .navigationTitle(Text(verbatim: "Typography"))
        .galleryTextSizeMenu()
    }

    private func sample(for role: TextRole) -> String {
        switch role {
        case .summaryTitle: "Session complete"
        case .currentChapterTitle: "Running Count"
        case .sheetTitle: "What's the running count?"
        case .rowTitle: "The right play is Double"
        case .body: "Cards stop at a random moment and ask for the count."
        case .callout: "Double soft 17 against 3–6, otherwise hit."
        case .secondary: "You chose Stand"
        case .footnote: "Single cards, 0.9 s each"
        case .caption: "M T W T F S S"
        case .keypadKey: "1 2 3"
        case .statValue: "2.4 s"
        }
    }
}

/// Spacing tokens as bars and radius tokens as tiles.
struct LayoutPage: View {
    private let spacings: [(String, CGFloat)] = [
        ("xxs", Spacing.xxs), ("xs", Spacing.xs), ("s", Spacing.s), ("m", Spacing.m), ("l", Spacing.l),
        ("xl", Spacing.xl), ("xxl", Spacing.xxl),
    ]
    private let radii: [(String, CGFloat)] = [
        ("radiusXS", Radius.xs), ("radiusS", Radius.s), ("radiusM", Radius.m), ("radiusL", Radius.l),
    ]

    var body: some View {
        List {
            Section {
                ForEach(spacings, id: \.0) { name, value in
                    HStack(spacing: Spacing.s) {
                        Text(verbatim: name)
                            .font(.body.monospaced())
                            .frame(width: 56, alignment: .leading)
                        Rectangle()
                            .fill(Palette.accent)
                            .frame(width: value, height: 16)
                        Text(verbatim: "\(Int(value)) pt")
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
            } header: {
                Text(verbatim: "Spacing")
            }
            Section {
                HStack(spacing: Spacing.m) {
                    ForEach(radii, id: \.0) { name, value in
                        VStack(spacing: Spacing.xxs) {
                            RoundedRectangle(cornerRadius: value, style: .continuous)
                                .fill(Palette.surface)
                                .strokeBorder(Palette.separator, lineWidth: 1)
                                .frame(width: 56, height: 56)
                            Text(verbatim: "\(name) \(Int(value))")
                                .font(.caption2.monospaced())
                                .foregroundStyle(Palette.textSecondary)
                        }
                    }
                }
            } header: {
                Text(verbatim: "Corner radii")
            } footer: {
                Text(verbatim: "Cards use 13 % of their width. Minimum hit target: 44 × 44 pt.")
            }
        }
        .navigationTitle(Text(verbatim: "Spacing and radii"))
    }
}

/// Each haptic event with a button that plays it.
struct HapticsPage: View {
    @Environment(\.hapticsEnabled) private var hapticsEnabled
    @State private var plays: [HapticEvent: Int] = [:]

    var body: some View {
        List {
            Section {
                ForEach(HapticEvent.allCases, id: \.self) { event in
                    Button {
                        plays[event, default: 0] += 1
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: description(of: event))
                                    .foregroundStyle(Palette.textPrimary)
                                Text(verbatim: "\(event.feedback)")
                                    .font(.caption.monospaced())
                                    .foregroundStyle(Palette.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "play.circle")
                                .foregroundStyle(Palette.accent)
                                .accessibilityHidden(true)
                        }
                    }
                    .haptic(event, trigger: plays[event, default: 0])
                }
            } footer: {
                Text(verbatim: hapticsEnabled ? "Haptics are on." : "Haptics are off in Settings, so nothing plays.")
            }
        }
        .navigationTitle(Text(verbatim: "Haptics"))
    }

    private func description(of event: HapticEvent) -> String {
        switch event {
        case .correctAnswer: "Correct flashcard answer"
        case .wrongAnswer: "Wrong answer"
        case .timerExpired: "Answer timer runs out"
        case .countCheck: "Cards stop for a count check"
        case .keypadKey: "Keypad key"
        case .correctCount: "Correct count"
        case .difficultyChanged: "Difficulty changed"
        case .milestoneCompleted: "Milestone completed"
        case .examPassed: "Exam passed"
        case .examNotYet: "Exam not yet passed"
        }
    }
}

#Preview("Colors") {
    NavigationStack { ColorsPage() }
}

#Preview("Typography") {
    NavigationStack { TypographyPage() }
}

#Preview("Spacing and radii") {
    NavigationStack { LayoutPage() }
}

#Preview("Haptics") {
    NavigationStack { HapticsPage() }
}
