import Foundation

/// The bundle that holds `Resources/` (counting systems, strategy charts, deviations), reachable from the tests,
/// whose own `Bundle.module` is the test bundle.
enum ResourceBundle {
    static var bundle: Bundle { .module }

    /// The JSON files in `Resources/<folder>`, sorted by file name.
    ///
    /// Lists the folder with `FileManager` because `Bundle.urls(forResourcesWithExtension:subdirectory:)` returns
    /// `[NSURL]` on Linux but `[URL]` on Apple platforms.
    static func jsonFiles(in folder: String) -> [URL] {
        let roots = [
            bundle.url(forResource: "Resources", withExtension: nil),
            bundle.resourceURL?.appendingPathComponent("Resources", isDirectory: true),
        ]
        for root in roots.compactMap(\.self) {
            let directory = root.appendingPathComponent(folder, isDirectory: true)
            if let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            {
                return files.filter { $0.pathExtension == "json" }.sorted {
                    $0.lastPathComponent < $1.lastPathComponent
                }
            }
        }
        return []
    }
}
