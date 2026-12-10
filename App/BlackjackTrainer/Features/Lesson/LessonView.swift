import DesignSystem
import SwiftUI
import TrainingKit

/// Any lesson: cards swiped sideways with dots on top. Reaching the last card and tapping Done marks the lesson
/// as seen. Present it full screen or in a sheet; it dismisses itself.
struct LessonView: View {
    let lesson: Lesson

    @Environment(TrainingStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index: Int

    init(lesson: Lesson, startingAt index: Int = 0) {
        self.lesson = lesson
        _index = State(initialValue: index)
    }

    private var isLast: Bool { index == lesson.cards.count - 1 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                LessonDots(count: lesson.cards.count, index: $index)
                TabView(selection: $index) {
                    ForEach(Array(lesson.cards.enumerated()), id: \.element.id) { position, card in
                        LessonCardPage(card: card, isActive: position == index)
                            .tag(position)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                Button(action: advance) {
                    if isLast {
                        Text("Done")
                    } else {
                        Text("Continue")
                    }
                }
                .buttonStyle(.primary)
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, Spacing.s)
            }
            .background(Palette.background)
            .navigationTitle(Text(LocalizedStringKey(lesson.title)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }

    private func advance() {
        guard isLast else {
            withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { index += 1 }
            return
        }
        // If saving fails the lesson only stays unmarked; there is nothing the user could do about it here.
        try? store.markLessonSeen(lesson.id)
        dismiss()
    }
}

private struct LessonDots: View {
    let count: Int
    @Binding var index: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(0..<count, id: \.self) { position in
                Capsule()
                    .fill(position == index ? Palette.accent : Palette.textTertiary.opacity(0.5))
                    .frame(width: position == index ? 20 : 8, height: 8)
            }
        }
        .animation(Motion.animation(Motion.standard, reduceMotion: reduceMotion), value: index)
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Card \(index + 1) of \(count)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: index = min(index + 1, count - 1)
            case .decrement: index = max(index - 1, 0)
            @unknown default: break
            }
        }
    }
}

private struct LessonCardPage: View {
    let card: LessonCard
    let isActive: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(LocalizedStringKey(card.title))
                    .textRole(.summaryTitle)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(card.blocks.enumerated()), id: \.offset) { _, block in
                    LessonBlockView(block: block, isActive: isActive)
                }
            }
            .foregroundStyle(Palette.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.l)
            .padding(.vertical, Spacing.m)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

extension Lesson {
    /// A shipped lesson for previews.
    static func preview(_ id: String) -> Lesson {
        // The file ships with the package and is checked by its tests.
        try! LessonLibrary.builtIn().lesson(id)!
    }
}

#Preview("Rules of the game") {
    LessonView(lesson: .preview("rules-of-the-game"))
        .previewEnvironment()
}

#Preview("Your moves") {
    LessonView(lesson: .preview("your-moves"))
        .previewEnvironment()
}

#Preview("Strategy chart") {
    LessonView(lesson: .preview("strategy-chart"))
        .previewEnvironment()
}

#Preview("Hi-Lo values") {
    LessonView(lesson: .preview("hi-lo-values"))
        .previewEnvironment()
}

#Preview("Running count") {
    LessonView(lesson: .preview("running-count"))
        .previewEnvironment()
}

#Preview("Hard hands card, dark") {
    LessonView(lesson: .preview("strategy-chart"), startingAt: 2)
        .previewEnvironment()
        .preferredColorScheme(.dark)
}

#Preview("Summary, large text") {
    LessonView(lesson: .preview("strategy-chart"), startingAt: 6)
        .previewEnvironment()
        .dynamicTypeSize(.accessibility2)
}
