import DesignSystem
import SwiftUI
import TrainingKit

/// Practice tab: every drill of the unlocked chapters. Choosing one opens its settings sheet; Start runs the
/// session as a full-screen cover and ends with the summary.
struct PracticeView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingStore.self) private var training
    @State private var configuring: DrillChoice?
    @State private var setups: [DrillKind: PracticeSetup] = [:]
    @State private var pendingLaunch: PracticeSetup?
    @State private var launch: Launch?

    private let curriculum = try? Curriculum.builtIn()

    struct Launch: Identifiable {
        let id = UUID()
        let setup: PracticeSetup
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(chapters) { chapter in
                    Section {
                        ForEach(chapter.drills, id: \.self) { drill in
                            Button {
                                configuring = DrillChoice(drill: drill)
                            } label: {
                                DrillRow(
                                    drill: drill, setup: setup(for: drill), stored: training.adaptiveState(for: drill))
                            }
                            .foregroundStyle(Palette.textPrimary)
                        }
                    } header: {
                        Text(
                            "Chapter \(chapter.number): \(chapter.localizedTitle)",
                            comment: "Practice tab section, e.g. 'Chapter 1: Basic strategy'")
                    }
                }
                if let locked = nextLockedChapter {
                    Section {
                        Label {
                            if curriculum?.chapters.first(where: { $0.number == locked.number - 1 })?.isIntroduction
                                == true
                            {
                                Text(
                                    "\(locked.localizedTitle) unlocks when you finish the introduction.",
                                    comment: "Practice tab footer: chapter 1 is locked until the introduction is done")
                            } else {
                                Text(
                                    "\(locked.localizedTitle) unlocks when you pass the chapter \(locked.number - 1) exam.",
                                    comment:
                                        "Practice tab footer about the next locked chapter, e.g. 'Running count unlocks when you pass the chapter 1 exam.'"
                                )
                            }
                        } icon: {
                            Image(systemName: "lock")
                        }
                        .textRole(.footnote)
                        .foregroundStyle(Palette.textSecondary)
                    }
                }
            }
            .navigationTitle("Practice")
            .settingsToolbarButton()
            .sheet(item: $configuring, onDismiss: startPending) { choice in
                let drill = choice.drill
                PracticeSettingsSheet(
                    setup: setup(for: drill),
                    stored: training.adaptiveState(for: drill)
                ) { setup in
                    setups[drill] = setup
                    pendingLaunch = setup
                    configuring = nil
                }
            }
            .fullScreenCover(item: $launch) { launch in
                DrillSessionView(setup: launch.setup)
            }
        }
    }

    private var progress: LearnerProgress {
        var progress = training.progress
        if settings.unlocksAllChapters, let curriculum {
            // Chapters still coming later too: the one after them needs their exam to count as passed.
            for chapter in curriculum.chapters {
                progress.passedExams[chapter.id] = progress.passedExams[chapter.id] ?? .distantPast
            }
        }
        return progress
    }

    private var chapters: [Chapter] {
        curriculum?.practiceChapters(progress: progress) ?? []
    }

    private var nextLockedChapter: Chapter? {
        guard let curriculum else { return nil }
        return curriculum.chapters.first { $0.isAvailable && !curriculum.isUnlocked($0, progress: progress) }
    }

    private func setup(for drill: DrillKind) -> PracticeSetup {
        setups[drill] ?? PracticeSetup(drill: drill)
    }

    private func startPending() {
        guard let pendingLaunch else { return }
        self.pendingLaunch = nil
        launch = Launch(setup: pendingLaunch)
    }
}

private struct DrillChoice: Identifiable {
    let drill: DrillKind
    var id: DrillKind { drill }
}

private struct DrillRow: View {
    let drill: DrillKind
    let setup: PracticeSetup
    let stored: AdaptiveController.State?

    var body: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: drill.systemImage)
                .font(.headline)
                .foregroundStyle(Palette.accent)
                .frame(width: 34, height: 34)
                .background(Palette.accentSoft, in: .rect(cornerRadius: Radius.s, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(drill.title)
                    .textRole(.rowTitle)
                Text(levelLine)
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.textTertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: HitTarget.minimum)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var levelLine: String {
        let level = setup.startLevel(stored: stored)
        let description = drill.levelDescription(level)
        switch setup.level {
        case .adaptive:
            return String(
                localized: "Level \(level) of \(drill.levelCount) · \(description)",
                comment: "Practice row: the adaptive level, e.g. 'Level 2 of 8 · A card every 1.5 s'")
        case .fixed:
            return String(
                localized: "Fixed level \(level) · \(description)",
                comment: "Practice row: a level the user fixed, e.g. 'Fixed level 4 · 5 s per hand'")
        }
    }
}

#Preview {
    PracticeView()
        .previewEnvironment()
}

#Preview("Every chapter unlocked, dark") {
    let settings = AppSettings.preview
    settings.unlocksAllChapters = true
    return PracticeView()
        .environment(settings)
        .environment(TrainingStore.preview())
        .preferredColorScheme(.dark)
}
