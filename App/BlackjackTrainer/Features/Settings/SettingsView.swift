import DesignSystem
import SwiftUI

/// Settings sheet: game rules, counting system, penetration, haptics. Placeholder until Stage 4.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label(
                        "Game rules, counting system and haptics will be set here.",
                        systemImage: "slider.horizontal.3"
                    )
                    .foregroundStyle(.secondary)
                }
                Section("Developer") {
                    NavigationLink {
                        DesignSystemGallery()
                    } label: {
                        Label("Design system", systemImage: "swatchpalette")
                    }
                }
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.appVersion)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) {
                        dismiss()
                    }
                }
            }
        }
    }
}

extension Bundle {
    /// Marketing version and build number, for example "0.1.0 (1)". Not localized: it is a version string.
    fileprivate var appVersion: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView()
}
