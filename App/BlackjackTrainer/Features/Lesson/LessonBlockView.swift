import DesignSystem
import SwiftUI
import TrainingKit

/// One block of a lesson card. `isActive` is true while its card is the one on screen.
struct LessonBlockView: View {
    let block: LessonBlock
    let isActive: Bool

    var body: some View {
        switch block {
        case .text(let key):
            Text(LocalizedStringKey(key))
                .textRole(.body)
        case .image(let image, let caption):
            VStack(alignment: .leading, spacing: Spacing.xs) {
                LessonImageView(image: image)
                if let caption {
                    Text(LocalizedStringKey(caption))
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        case .animation(let animation):
            LessonAnimationView(animation: animation, isActive: isActive)
        case .interactive(.handValue):
            HandValueDemo()
        case .interactive(.runningCount):
            RunningCountDemo()
        case .interactive(.trueCount):
            TrueCountDemo()
        case .interactive(.shoeVersusMachine):
            ShoeVersusMachineDemo()
        case .interactive(.penetration):
            PenetrationDemo()
        case .question(let question):
            LessonQuestionView(question: question)
        case .summary(let points):
            LessonSummaryView(points: points)
        }
    }
}

/// A check question: pick an answer, see the right one and why. Nothing is scored or stored.
private struct LessonQuestionView: View {
    let question: LessonQuestion

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var chosen: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(LocalizedStringKey(question.prompt))
                .textRole(.rowTitle)
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                Button {
                    // The first answer stays.
                    guard chosen == nil else { return }
                    withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { chosen = index }
                } label: {
                    HStack {
                        Text(LocalizedStringKey(option))
                        if let mark = mark(for: index) {
                            Image(systemName: mark.symbol)
                                .foregroundStyle(mark.color)
                                .accessibilityLabel(mark.label)
                        }
                    }
                }
                .buttonStyle(.secondary)
                .allowsHitTesting(chosen == nil)
            }
            if chosen != nil {
                Text(LocalizedStringKey(question.explanation))
                    .textRole(.callout)
                    .transition(.feedbackPanel(reduceMotion: reduceMotion))
            }
        }
        .padding(Spacing.m)
        .background(Palette.surface, in: .rect(cornerRadius: Radius.l, style: .continuous))
    }

    /// After answering: a check on the right answer, a cross on a wrong choice.
    private func mark(for index: Int) -> (symbol: String, color: Color, label: Text)? {
        guard let chosen else { return nil }
        if index == question.answer { return ("checkmark", Palette.success, Text("Right answer")) }
        if index == chosen { return ("xmark", Palette.error, Text("Your answer, not right")) }
        return nil
    }
}

/// The cheat sheet at the end of a lesson.
private struct LessonSummaryView: View {
    let points: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(points.enumerated()), id: \.element) { index, point in
                if index > 0 {
                    Divider().overlay(Palette.separator)
                }
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Palette.accent)
                        .accessibilityHidden(true)
                    Text(LocalizedStringKey(point))
                        .textRole(.body)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Spacing.s)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, Spacing.m)
        .background(Palette.surface, in: .rect(cornerRadius: Radius.l, style: .continuous))
    }
}
