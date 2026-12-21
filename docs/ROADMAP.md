# Roadmap

Stages in order. Each stage becomes a GitHub milestone; each bullet becomes one or more issues with acceptance criteria. No time estimates — we implement so that we finish before the deadline.

## Stage 0 — Foundation

- Swift package `BlackjackKit` with targets `BlackjackCore`, `TrainingKit` and test targets.
- `project.yml` (XcodeGen) with the app and `DesignSystem` targets, `codemagic.yaml`, Info.plist settings; iOS 26, iPhone only, Swift 6. (xtool dropped for now, see D14.)
- Empty app with the tab bar: Learn, Practice, Voice (placeholder), Stats, Library; settings entry.
- `Localizable.xcstrings` and asset catalog wired in; app icon placeholder.
- `.gitignore`, swift-format config, `.claude/settings.json` (allow `swift test`, `swift build`).
- GitHub Actions: `swift test` + iOS build on PRs.
- Issue and PR templates, labels, milestones, project board.
- **Verify:** the user builds in Xcode and runs on Simulator/device; the teammate installs a Codemagic build through TestFlight. Only then continue.
- Branch protection on `main`: PR required, CI green required, approvals not required for now.

## Stage 1 — Visual design

- 2–3 visual directions as clickable mockups of: chapter map, strategy flashcard, running count drill, session summary.
- Choose one direction (or mix) and refine.
- Write down the design tokens: colors (light/dark), typography, spacing, card style, table felt, buttons, haptics.

## Stage 2 — BlackjackCore

- Cards, shoe (seeded RNG, penetration, CSM mode), hands, rule set.
- `CountingSystem` + Hi-Lo from JSON; running count, true count (half-deck steps).
- Strategy chart model + default chart (6D, S17, DAS, LS) from a verified reference; `StrategyAdvisor` with compound actions.
- Deviations (Illustrious 18, Fab 4 for Hi-Lo) from a verified reference; adopt that reference's true count rounding convention (D10).
- Dealer play and full round settlement.
- Test vectors in JSON; full test coverage of the above.

## Stage 3 — TrainingKit

- `Drill` protocol, `TrainingSession` with event stream.
- Drills: rules quiz, strategy flashcards, Hi-Lo values, running count (single, groups, deck countdown).
- `AdaptiveController`, mastery per situation, spaced repetition.
- Chapter definitions, milestones, exam conditions.
- Tests for all of it.

## Stage 4 — DesignSystem and app shell

- DesignSystem in code: tokens, `PlayingCardView`, table background, answer buttons, numeric keypad, progress ring, haptics; component gallery with previews.
- SwiftData models and persistence of results and progress.
- Settings screen (rules, counting system, penetration, haptics).

## Stage 5 — Core learning experience (chapters 1–2)

- Home map with chapters, milestones, locked/unlocked state, Continue.
- Generic `LessonView` and lesson JSON format; lessons for chapters 1 and 2.
- Strategy flashcards screen with feedback and chart fragment.
- Running count screens: single cards, groups, deck countdown, review strip.
- Exam and test-out flow; session summary screen.
- Practice tab with drill settings.

## Stage 6 — Stats, Library, onboarding

- Stats: charts over time, streak calendar, strategy heatmap.
- Library: lessons, interactive strategy chart, glossary.
- First-launch onboarding with level choice.

## Stage 6b — Introduction (chapter 0)

- Guided rounds as data (`IntroScenario`, `IntroGame` on `TableGame`): stand, hit, bust, soft hand, blackjack, double, split, surrender, dealer's rules, other players, free rounds.
- Chapter 0 on the Learn map, in Continue and in onboarding (three-way level question); chapter 1 unlocks after it, and nobody with earlier progress is sent back (D23).

## Stage 7 — Advanced chapters (3–5)

- True count drills incl. discard-tray estimation; betting drill.
- Lesson "When counting makes sense" with shoe-vs-CSM chart and penetration slider.
- Deviations drill.
- Running count table view; full casino table (chapter 5) with session summary and replay.

## Stage 8 — Voice mode

- Move the Realtime client from the prototype into `VoiceKit`; refactor to Swift 6 / `@Observable`.
- Backend: server-side instructions and tool definitions, endpoint protection, spending limit, URL in build config.
- Tool bridge to `TrainingKit`; bring the Voice tab back into the tab bar (it was replaced by Charts, D23) with session types, status, transcript, pause/end.
- Interruptions, route changes, lock-screen info; results saved to stats.
- Prompt test conversations, including off-topic attempts.

## Stage 9 — Polish and release

- Animations, performance check in Instruments, empty and error states, app icon.
- Accessibility pass (VoiceOver, Dynamic Type, Reduce Motion, contrast).
- UI tests for main flows.
- TestFlight, testing with friends, fixes.
- Optional: Polish localization.
- Course documentation and demo.
