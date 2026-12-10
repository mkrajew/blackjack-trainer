import DesignSystem
import SwiftUI
import TrainingKit

/// Stats tab: accuracy and answer time over days per chapter, the practice calendar and the strategy heatmap
/// (docs/LEARNING.md, Stats). Everything comes from the stored answers (D19); TrainingKit does the sums.
struct StatsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(TrainingStore.self) private var training

    var body: some View {
        NavigationStack {
            Group {
                if let data = StatsData(training: training, rules: settings.rules) {
                    if data.isEmpty {
                        ContentUnavailableView(
                            "No statistics yet",
                            systemImage: "chart.bar.xaxis",
                            description: Text(
                                "Your accuracy, answer times and strategy mistakes will appear here after your first session."
                            )
                        )
                    } else {
                        StatsContent(data: data)
                    }
                } else {
                    ContentUnavailableView(
                        "Statistics not available",
                        systemImage: "chart.bar.xaxis",
                        description: Text("The chapters could not be loaded.", comment: "Stats tab error"))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.background)
            .navigationTitle("Stats")
            .settingsToolbarButton()
        }
    }
}

/// The three sections, from worked-out data.
struct StatsContent: View {
    let data: StatsData

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                ChapterProgressSection(chapters: data.chapters, start: data.start, end: data.end)
                PracticeCalendarSection(days: data.practiceDays)
                if let heatmap = data.heatmap {
                    StrategyHeatmapSection(heatmap: heatmap)
                }
            }
            .padding(.horizontal, Spacing.m)
            .padding(.top, Spacing.s)
            .padding(.bottom, Spacing.xl)
        }
    }
}

/// A section title with an optional line under it.
struct StatsSectionHeader: View {
    let title: Text
    var subtitle: Text?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            title
                .textRole(.sheetTitle)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                subtitle
                    .textRole(.footnote)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
    }
}

/// A number with its label under a 2 pt rule, as on the session summary.
struct StatTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(value)
                .textRole(.statValue)
                .monospacedDigit()
                .foregroundStyle(Palette.textPrimary)
            Text(label)
                .textRole(.footnote)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.textPrimary).frame(height: 2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Stat tiles side by side, stacked at accessibility text sizes.
struct StatTiles<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.m)) : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.m))
        layout { content }
    }
}

#Preview("A week of practice") {
    StatsView()
        .previewEnvironment()
}

#Preview("Before the first session") {
    StatsView()
        .environment(AppSettings.preview)
        .environment(TrainingStore.preview(samples: false))
}

#Preview("Dark, large text") {
    StatsView()
        .previewEnvironment()
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility2)
}
