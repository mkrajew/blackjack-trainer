import DesignSystem
import SwiftUI

@main
struct BlackjackTrainerApp: App {
    @State private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(\.hapticsEnabled, settings.hapticsEnabled)
        }
    }
}
