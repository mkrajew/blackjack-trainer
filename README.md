# Blackjack Trainer

[![CI](https://github.com/mkrajew/blackjack-trainer/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/mkrajew/blackjack-trainer/actions/workflows/ci.yml)

iOS app for mastering blackjack: basic strategy, card counting (Hi-Lo and more), adaptive drills and casino table practice. Built with SwiftUI.

> Status: planning done, implementation starting. See the [roadmap](docs/ROADMAP.md).

## What it does

- **Learning path** of five chapters — Basic Strategy, Running Count, True Count & Betting, Deviations, Casino Table — with lessons, adaptive drills and exams.
- **Practice** any unlocked drill with your own settings.
- **Stats** with progress over time and a heatmap of your strategy mistakes.
- **Voice mode** (planned): hands-free training with the screen locked — cards read aloud, count checks, strategy quizzes.

## Docs

- [Vision](docs/VISION.md)
- [Learning design](docs/LEARNING.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Roadmap](docs/ROADMAP.md)
- [Decisions](docs/DECISIONS.md)
- [TestFlight builds](docs/TESTFLIGHT.md)

## Getting started

Requirements: Xcode 27, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). The app targets iOS 26 and iPhone.

1. Personal signing: copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and set your team ID. On a free Apple account, keep a bundle ID suffix such as `.dev` (the App Store bundle ID belongs to the paid team).
2. Generate and open the project:

   ```bash
   xcodegen generate
   open BlackjackTrainer.xcodeproj
   ```

   Run `xcodegen generate` again after changing `project.yml` or `Config/`. Files added in `App/` are picked up by Xcode automatically.

Logic tests (no simulator needed, also run on Linux):

```bash
swift test --package-path BlackjackKit
```

Layout and build setup: [Architecture](docs/ARCHITECTURE.md#repository-layout). TestFlight builds through Codemagic: [TestFlight](docs/TESTFLIGHT.md).
