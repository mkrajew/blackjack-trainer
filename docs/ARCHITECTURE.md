# Architecture

## Overview

```
┌──────────────────────────────────────────────────────────┐
│ BlackjackTrainer (app)  SwiftUI screens, navigation,     │
│                         SwiftData models, lessons UI     │
├───────────────┬──────────────────────┬───────────────────┤
│ DesignSystem  │ TrainingKit          │ VoiceKit (later)  │
│ colors, type, │ drills, sessions,    │ ChatGPT Realtime  │
│ card view,    │ adaptive difficulty, │ client + tool     │
│ buttons,      │ scoring, mastery,    │ bridge to         │
│ haptics       │ spaced repetition    │ TrainingKit       │
├───────────────┴──────────────────────┴───────────────────┤
│ BlackjackCore   cards, shoe, hands, rules, counting      │
│                 systems, strategy, deviations, rounds    │
└──────────────────────────────────────────────────────────┘
```

Dependencies point downward only. `BlackjackCore` and `TrainingKit` import **Foundation only** (no SwiftUI, UIKit, SwiftData), so they build and test with plain `swift test` on any machine and in Linux CI.

## Repository layout

One Swift package with several targets (friendlier to xtool than several nested packages), plus XcodeGen for the Xcode project.

```
Package.swift              SwiftPM: all targets; used by xtool, CI and Xcode
project.yml                XcodeGen: generates BlackjackTrainer.xcodeproj (not committed)
xtool.yml                  xtool config (bundle ID, Info.plist)
codemagic.yaml             remote iOS builds / TestFlight
Sources/
  BlackjackCore/           + Resources/ (counting systems, strategy charts, deviations as JSON)
  TrainingKit/
  DesignSystem/
  BlackjackTrainer/        app: @main, features, Localizable.xcstrings, Assets.xcassets, lessons JSON
Tests/
  BlackjackCoreTests/      + test vectors (JSON)
  TrainingKitTests/
docs/
.github/workflows/         CI
```

The exact wiring between `Package.swift`, `project.yml` and `xtool.yml` (especially resources: asset catalog, String Catalog, JSON) is settled and verified in Stage 0, with both the Xcode and the xtool build.

## BlackjackCore

Pure game domain, deterministic.

- `Rank`, `Suit`, `Card`.
- `Shoe` — number of decks, shuffle, penetration / cut card, discard count. Takes an injectable **seeded random number generator** so tests and replays are reproducible. A CSM mode for the lesson demo.
- `Hand` — total, soft/hard, pair, blackjack, busted, split/double state.
- `RuleSet` — decks, dealer hits/stands soft 17, double after split, double restrictions, surrender, blackjack payout, max splits, resplit aces.
- `CountingSystem` — loaded from JSON. Shape (draft):
  ```swift
  protocol CountingSystem {
      var id: String { get }
      var name: String { get }
      var isBalanced: Bool { get }                 // KO is unbalanced
      func tag(for rank: Rank) -> Double           // Double: Wong Halves uses ±0.5
      func initialRunningCount(decks: Int) -> Double // non-zero for unbalanced systems
      var usesTrueCount: Bool { get }
      var sideCounts: [SideCount] { get }          // e.g. aces for Hi-Opt II
  }
  ```
  `Counter` tracks running count; `TrueCount` converts using decks remaining and a single rounding convention matching the index reference (D10 in DECISIONS.md).
- `StrategyChart` — per `RuleSet`, from JSON. Cells use compound actions (e.g. `Dh` = double if allowed, else hit; `Ds` = double else stand; `Rh` = surrender else hit; `P`/`Ph` split, split if DAS else hit).
- `StrategyAdvisor` — resolves the action for a concrete situation (hand, dealer up card, what is allowed right now), plus `Deviation` lookup by counting system and true count.
- `Round` / `Dealer` — plays a full round (dealing, player actions, dealer play, settlement) for the table mode and simulations.

### Data and test vectors

- Counting systems, charts and deviations live in JSON under `Sources/BlackjackCore/Resources`. **Every value is verified against a published reference** and that reference is named in the file.
- `Tests/BlackjackCoreTests` contains **test vectors in JSON**: e.g. `{ "rules": "6D-S17-DAS-LS", "hand": ["T","6"], "dealer": "T", "tc": 0, "expected": "S" }`. They are the shared specification; any implementation must pass them.

## TrainingKit

Turns the domain into learning.

- **`Drill`** protocol: produces questions, evaluates answers, exposes current difficulty parameters. Implementations: rules quiz, strategy flashcards, Hi-Lo values, running count (single / groups / deck countdown / table), true count, betting, deviations, table session.
- **`TrainingSession`** — runs a drill and emits **events** as an `AsyncStream` (`showCards`, `askQuestion`, `answerEvaluated`, `difficultyChanged`, `finished`). The visual UI and, later, the voice bridge both consume the same events — that is what makes the voice mode a new presentation, not new logic.
- **`AdaptiveController`** — reads a window of recent results and moves difficulty parameters up or down. Thresholds in one config struct.
- **Mastery & spaced repetition** — per-situation mastery for strategy (≈340 situations), Leitner-style scheduling of missed items.
- **Chapters, milestones, exams** — chapter definitions (which drills, milestone criteria, exam conditions) as data.
- **Results** — plain value types that the app persists; TrainingKit itself does not depend on SwiftData.

## DesignSystem

Colors (light/dark), typography helpers over Dynamic Type text styles, spacing, `PlayingCardView` (drawn in SwiftUI, scalable, animatable), table felt background, answer buttons, numeric keypad, progress ring, haptic helpers. Includes a component gallery screen with previews.

## BlackjackTrainer (app)

- Feature folders: `Home`, `Lesson`, `Drills/…`, `Exam`, `Practice`, `Stats`, `Library`, `Settings`, `Onboarding`, `Voice` (placeholder).
- `@Observable` view models per screen; they subscribe to `TrainingSession` events.
- **SwiftData** models: session records, answers, per-situation mastery, chapter progress, settings.
- `Localizable.xcstrings` for all strings; lessons JSON uses string keys from the catalog.
- Navigation: `TabView` (Learn, Practice, Voice, Stats, Library) with a `NavigationStack` per tab.

## VoiceKit (later stage)

Moved and refactored from the prototype (WebRTC + OpenAI Realtime, ephemeral token from a small Node backend on Cloud Run).

- Session instructions and tool definitions are set **server-side** in the backend; the client cannot change them.
- The assistant calls tools (`start_drill`, `next_cards`, `submit_count`, `next_strategy_question`, `submit_decision`, `get_stats`, `end_session`); the tool bridge executes them on `TrainingKit` and returns results.
- Backend hardening is required before release because the repo is public: protect the token endpoint (App Attest or a secret + rate limiting), spending limit on the OpenAI project, backend URL in build config, not in code.
- Background audio (`UIBackgroundModes: audio`, `.playAndRecord`), interruptions (calls), route changes (headphones unplugged → pause), Now Playing info on the lock screen.

## Testing

- **Logic**: Swift Testing in `BlackjackCoreTests` and `TrainingKitTests`, including JSON test vectors and seeded simulations. Run with `swift test`; required in CI.
- **UI**: `#Preview` for every screen and component; a few UI tests for the main flows (finish a drill, pass an exam).
- **Manual**: the user builds and checks on the Simulator and device; TestFlight after each larger stage.

## CI / builds

- GitHub Actions on every PR: `swift test` for logic targets; iOS build of the app on a macOS runner (public repo — free minutes).
- Codemagic: signed builds to TestFlight (same approach as the prototype).
