import DesignSystem
import SwiftUI
import TrainingKit

/// Continue, in the tab view's bottom accessory: a play circle, "Continue" and where it resumes (docs/DESIGN.md,
/// Learn). TrainingKit decides the next step; with nothing left it points to the Practice tab.
struct ContinueAccessory: View {
    let step: NextStep?
    let onContinue: (NextStep) -> Void
    let onPractice: () -> Void

    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        Button {
            if let step { onContinue(step) } else { onPractice() }
        } label: {
            HStack(spacing: Spacing.s) {
                Image(systemName: step == nil ? "target" : "play.fill")
                    .font(placement == .inline ? .footnote : .body)
                    .foregroundStyle(Palette.background)
                    .frame(width: circleSize, height: circleSize)
                    .background(Palette.textPrimary, in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Group {
                        if step == nil {
                            Text("Keep practicing", comment: "Continue accessory when every chapter is passed")
                        } else {
                            Text("Continue", comment: "Continue accessory title")
                        }
                    }
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.textPrimary)
                    if placement != .inline {
                        Text(detail)
                            .textRole(.footnote)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: HitTarget.minimum)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(detail))
    }

    private var circleSize: CGFloat { placement == .inline ? 30 : 44 }

    private var detail: String {
        step?.detail
            ?? String(
                localized: "Every chapter passed. Pick a drill in Practice.",
                comment: "Continue accessory when every chapter is passed")
    }
}

#Preview("Continue") {
    let chapter = try! Curriculum.builtIn().chapters[0]
    TabView {
        Tab("Learn", systemImage: "graduationcap") {
            Color.clear
        }
        Tab("Practice", systemImage: "target") {
            Color.clear
        }
    }
    .tabViewBottomAccessory {
        ContinueAccessory(
            step: .drill(.strategyFlashcards, milestone: chapter.milestones[1]), onContinue: { _ in }, onPractice: {})
    }
}

#Preview("Continue, lesson, dark") {
    TabView {
        Tab("Learn", systemImage: "graduationcap") {
            Color.clear
        }
    }
    .tabViewBottomAccessory {
        ContinueAccessory(
            step: .lesson(try! LessonLibrary.builtIn().lesson("your-moves")!), onContinue: { _ in }, onPractice: {})
    }
    .preferredColorScheme(.dark)
}

#Preview("Every chapter passed") {
    TabView {
        Tab("Learn", systemImage: "graduationcap") {
            Color.clear
        }
    }
    .tabViewBottomAccessory {
        ContinueAccessory(step: nil, onContinue: { _ in }, onPractice: {})
    }
}
