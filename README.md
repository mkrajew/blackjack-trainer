# Blackjack Trainer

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

## Getting started

Requirements: Xcode 26, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
open BlackjackTrainer.xcodeproj
```

Logic tests:

```bash
swift test
```

Build setup details land with Stage 0.
