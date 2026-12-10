import SwiftUI

/// Stats tab: accuracy and answer time over days, streak calendar, strategy heatmap. Placeholder until Stage 6.
struct StatsView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "No statistics yet",
                systemImage: "chart.bar.xaxis",
                description: Text(
                    "Your accuracy, answer times and strategy mistakes will appear here after your first session."
                )
            )
            .navigationTitle("Stats")
            .settingsToolbarButton()
        }
    }
}

#Preview {
    StatsView()
        .environment(AppSettings.preview)
}
