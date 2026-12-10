import SwiftUI

extension View {
    /// The environment the app gives every screen, with fresh preview settings and an in-memory training store
    /// holding a week of sample practice.
    func previewEnvironment() -> some View {
        environment(AppSettings.preview)
            .environment(TrainingStore.preview())
    }
}
