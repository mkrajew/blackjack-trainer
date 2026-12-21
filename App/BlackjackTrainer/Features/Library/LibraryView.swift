import DesignSystem
import SwiftUI
import TrainingKit

/// Library tab: the strategy chart, the glossary, the introduction's rulebook and the lessons finished so far.
struct LibraryView: View {
    @Environment(TrainingStore.self) private var training
    @State private var lesson: Lesson?

    private let lessons = try? LessonLibrary.builtIn()
    private let curriculum = try? Curriculum.builtIn()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        StrategyChartScreen()
                    } label: {
                        Label("Strategy chart", systemImage: "tablecells")
                    }
                    NavigationLink {
                        GlossaryView()
                    } label: {
                        Label("Glossary", systemImage: "character.book.closed")
                    }
                } header: {
                    Text("Reference", comment: "Library section with the strategy chart and the glossary")
                }
                Section {
                    if seenLessons.isEmpty {
                        Text("Lessons you finish appear here, ready to read again.")
                            .textRole(.footnote)
                            .foregroundStyle(Palette.textSecondary)
                    } else {
                        ForEach(seenLessons) { entry in
                            Button {
                                lesson = entry
                            } label: {
                                LessonRow(lesson: entry, chapter: curriculum?.chapter(entry.chapter))
                            }
                            .foregroundStyle(Palette.textPrimary)
                        }
                    }
                } header: {
                    Text("Lessons", comment: "Library section with the lessons already read")
                }
            }
            .navigationTitle("Library")
            .settingsToolbarButton()
            .fullScreenCover(item: $lesson) { lesson in
                LessonView(lesson: lesson)
            }
        }
    }

    /// In reading order; lessons not finished yet are left out, except the introduction's rulebook, which is always
    /// there to look things up.
    private var seenLessons: [Lesson] {
        let seen = training.progress.seenLessons
        return lessons?.lessons.filter {
            seen.contains($0.id) || curriculum?.chapter($0.chapter)?.isIntroduction == true
        }
            ?? []
    }
}

private struct LessonRow: View {
    let lesson: Lesson
    let chapter: Chapter?

    var body: some View {
        HStack(spacing: Spacing.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(lesson.title))
                    .textRole(.rowTitle)
                if let chapter {
                    Group {
                        if chapter.isIntroduction {
                            Text("Rulebook", comment: "Library: the introduction's reference lessons")
                        } else {
                            Text(
                                "Chapter \(chapter.number): \(chapter.localizedTitle)",
                                comment: "Practice tab section, e.g. 'Chapter 1: Basic strategy'")
                        }
                    }
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textSecondary)
                }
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
}

#Preview("No lessons yet") {
    LibraryView()
        .previewEnvironment()
}

#Preview("Two lessons read, dark") {
    let store = TrainingStore.preview()
    try? store.markLessonSeen("rules-of-the-game")
    try? store.markLessonSeen("your-moves")
    return LibraryView()
        .environment(AppSettings.preview)
        .environment(store)
        .preferredColorScheme(.dark)
}
