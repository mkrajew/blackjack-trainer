# TestFlight builds (Codemagic)

Signed builds go to TestFlight through the Codemagic workflow `ios-testflight` in [`codemagic.yaml`](../codemagic.yaml). It needs the team's paid Apple Developer account. Everything below is one-time setup; credentials stay in Apple's and Codemagic's dashboards, never in the repo.

## 1. Apple Developer

- **Identifiers → App IDs:** register `pl.blackjacktrainer.app` (no extra capabilities needed for now).
- The bundle ID is set in [`Config/Base.xcconfig`](../Config/Base.xcconfig) and in `codemagic.yaml`; change both together.

## 2. App Store Connect

- **Apps → New App:** platform iOS, bundle ID `pl.blackjacktrainer.app`, SKU of your choice. The App Store name must be unique across the whole store, so "Blackjack Trainer" alone may be taken; the name under the icon on the phone comes from `CFBundleDisplayName` and stays "Blackjack Trainer".
- **TestFlight → Internal Testing:** create a group named `WPAM` (the name used in `codemagic.yaml`) with automatic distribution, and add the testers. Internal testers must be App Store Connect users of the team (Users and Access).

## 3. Codemagic

- **Add application:** the GitHub repository `mkrajew/blackjack-trainer`, configured from `codemagic.yaml`.
- **Team integrations → Developer Portal:** an App Store Connect API key named `AppsAuthenticator` (the name used in `codemagic.yaml`). An existing integration with this name from another app can be reused.
- Codemagic fetches or creates the signing certificate and the App Store profile through that key; no files to upload.

## 4. Build

Start the workflow **iOS TestFlight** by hand in Codemagic (it has no automatic trigger). It installs XcodeGen, generates the project, signs with the App Store profile, sets the build number to Codemagic's `PROJECT_BUILD_NUMBER` and uploads the IPA. After Apple finishes processing (usually 10–30 minutes), the build appears in TestFlight for the `WPAM` group.

## Troubleshooting

- **Xcode version not available:** `codemagic.yaml` pins `xcode: 27.2`, the version the team and GitHub CI use. If Codemagic does not offer it yet, use the closest available version temporarily.
- **Upload rejected for a duplicate build number:** builds uploaded outside Codemagic can collide with `PROJECT_BUILD_NUMBER`. Add an offset in the "Build signed IPA" step, e.g. `CURRENT_PROJECT_VERSION=$((PROJECT_BUILD_NUMBER + 100))`, so it is above the highest build number in App Store Connect.
- **Missing icon, purpose string or other upload validation error:** fix it in `project.yml` (Info.plist values are build settings there) or the asset catalog, not in the generated project.
