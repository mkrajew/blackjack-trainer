import SwiftUI

/// Adds the gear button that opens the settings sheet. Applied to the root screen of every tab.
private struct SettingsToolbarButton: ViewModifier {
    @State private var isShowingSettings = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") {
                        isShowingSettings = true
                    }
                }
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
            }
    }
}

extension View {
    /// Adds the settings gear button to the navigation bar.
    func settingsToolbarButton() -> some View {
        modifier(SettingsToolbarButton())
    }
}

#Preview {
    NavigationStack {
        Text(verbatim: "Screen content")
            .navigationTitle(Text(verbatim: "Preview"))
            .settingsToolbarButton()
    }
    .environment(AppSettings.preview)
}
