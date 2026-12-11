# Design

The visual design of the app: direction, tokens and component specs. Chosen in Stage 1 ([D15](DECISIONS.md)); built as code in the `DesignSystem` target in Stage 4. Colors and spacing in the app come only from `DesignSystem`, and `DesignSystem` follows this file.

Reference mockups (private claude.ai artifacts, with copies in [artifacts/](artifacts/) that open in any browser):
- Instrument Direction Mockup ([copy](artifacts/stage1-instrument-direction.html), [live](https://claude.ai/artifact/UMWrE9VCdBDJZbekU2ajiF)): the chosen direction, four screens in light and dark.
- Trainer Visual Directions ([copy](artifacts/stage1-visual-directions.html), [live](https://claude.ai/artifact/631vFuaL9eJ56TVsZo77JT)): the three directions we compared.

The mockups are HTML, so Liquid Glass, SF Symbols and SF Pro are only approximated there. Where a mockup and this file differ, this file wins.

## Direction: Instrument

A precise training tool. Monochrome surfaces, one cobalt accent for progress and selection, large tabular numerals, and a flat board with a faint grid instead of green felt. The only warm elements are the playing cards: rounded, bold, with an amber back. Nothing on screen competes with the cards while the user counts.

Principles:
- **Native first.** System navigation, tab bar, sheets, toolbars and Liquid Glass. We style content, not system chrome.
- **Glass for chrome, solid for content.** Liquid Glass only on controls that float over content (tab bar, toolbar buttons, bottom accessory, sheets, toasts). Cards, the board, the answer pad and the strategy chart are solid.
- **Cobalt means progress or selection.** Never decoration. Success and error keep their own colors.
- **Amber means a face-down card.** No other element uses it.
- **Color is never the only cue.** Chart cells keep their letters, answer buttons keep their labels, states have icons or text.

## Color

Each token is a color asset in `DesignSystem` with an Any and a Dark appearance. Names are semantic: use `textSecondary`, not "gray". In code they are `Palette.textSecondary` and so on.

The tables below are the source of truth: `python3 scripts/design-colors.py` writes the color assets, `Palette.swift` and the app's `AccentColor` (`accent`) from them, and CI fails if the assets drift from this file or if a ratio in the Contrast table is wrong. Change a color here, then run the script.

### App surfaces and text

| Token | Light | Dark | Use |
|---|---|---|---|
| `background` | `#FFFFFF` | `#000000` | Screen background; answer pad background |
| `surface` | `#F3F3F5` | `#141416` | Grouped rows, stat tiles, keypad keys, week strip days |
| `fill` | `#E7E7EB` | `#242427` | Progress tracks, chips, keypad display, secondary buttons |
| `separator` | `#E2E2E6` | `#29292D` | Hairlines between rows and sections |
| `key` | `#FFFFFF` | `#1C1C1F` | Answer pad buttons |
| `textPrimary` | `#0A0A0B` | `#F4F4F6` | Text, primary button fill (with `background` as label color) |
| `textSecondary` | `#595960` | `#A3A3AA` | Secondary text, captions, locked chapters |
| `textTertiary` | `#86868D` | `#6E6E75` | Non-text only: chevrons, empty milestone rings, sheet grabber. Never for reading text |
| `accent` | `#1645E0` | `#7592FF` | Progress, selection, links, current chapter, today in the week strip |
| `onAccent` | `#FFFFFF` | `#000A24` | Label on an `accent` fill |
| `accentSoft` | `#E8EDFF` | `#141C3A` | Icon tiles behind `accent` icons |

### Status

| Token | Light | Dark | Use |
|---|---|---|---|
| `success` | `#0F7A52` | `#34C38A` | Correct answer: button fill, ring, frame flash, toast icon |
| `onSuccess` | `#FFFFFF` | `#00140C` | Label on a `success` fill |
| `error` | `#CC2B23` | `#FF6157` | Wrong answer: button ring, icon |
| `errorSoft` | `#FDE7E5` | `#3A1513` | Circle behind the error icon |
| `warning` | `#995700` | `#FFB54A` | "Needs review" badge text |
| `warningSoft` | `#FBEFDC` | `#33240C` | "Needs review" badge background |

### Board (drill table)

| Token | Light | Dark | Use |
|---|---|---|---|
| `board` | `#ECECEF` | `#0C0C0E` | Board edge |
| `boardCenter` | `#F6F6F8` | `#17171A` | Board center (radial gradient) |
| `boardGrid` | black 4.5 % | white 4 % | 1 pt grid lines every 24 pt |
| `onBoard` | `#0A0A0B` | `#F4F4F6` | Titles and icons on the board |
| `onBoardSecondary` | `#55555C` | `#A3A3AA` | "Dealer", "You", subtitles, hint text |
| `timerTrack` | black 10 % | white 14 % | Answer timer track; the fill is `onBoard` |

### Playing cards

| Token | Light | Dark | Use |
|---|---|---|---|
| `cardFace` | `#FFFFFF` | `#F4F6F8` | Card face; also the 5 pt border of the back |
| `suitRed` | `#D0263A` | `#D0263A` | Hearts, diamonds |
| `suitBlack` | `#161B20` | `#161B20` | Spades, clubs |
| `cardEdge` | black 12 % | black 12 % | 0.5 pt outline |
| `cardBack` | `#F2A516` | `#F2A516` | Back fill, with white dots (see Playing card) |

### Actions (strategy chart, legend, summary pills)

Muted tints, one per action, so the chart reads as a picture. The letter is always shown. Answer buttons stay neutral (`key`).

| Action | Letter | Fill light | Text light | Fill dark | Text dark |
|---|---|---|---|---|---|
| Hit | H | `#F2E2C2` | `#5A3D00` | `#3D3220` | `#F0D9A8` |
| Stand | S | `#DBE4F2` | `#1D3557` | `#22304A` | `#C9D8F2` |
| Double (D, Ds) | D, Ds | `#D6EADB` | `#1D4A2A` | `#21382A` | `#C2E3CB` |
| Split | P | `#E5DDF2` | `#3D2A66` | `#322A48` | `#DDD0F5` |
| Surrender | R | `#E6E3DE` | `#3F3B35` | `#33312D` | `#DDD8CF` |

These tints are reused for the action legend under the strategy heatmap (Stats) and the Library chart.

### Mistake heatmap (Stats)

The strategy heatmap colours each chart cell by how often the user answers it wrong (latest 10 answers). One warm ramp, lightest for few mistakes; the chart letter stays in every cell. A cell never asked is `background` with a 1 pt `separator` ring and a `textSecondary` letter; a cell always answered right is `surface` with a `textPrimary` letter.

| Token | Light | Dark | Use |
|---|---|---|---|
| `heatLow` | `#FCE3D3` | `#3B2014` | Heatmap cell wrong in under 15 % of answers |
| `onHeatLow` | `#7A2A0A` | `#F5C6AE` | Letter on `heatLow` |
| `heatMedium` | `#F7B08F` | `#6B2D17` | Heatmap cell wrong in 15–35 % of answers |
| `onHeatMedium` | `#5A1A03` | `#FFD8C6` | Letter on `heatMedium` |
| `heatHigh` | `#C2361F` | `#F26A52` | Heatmap cell wrong in 35 % of answers or more |
| `onHeatHigh` | `#FFFFFF` | `#1F0500` | Letter on `heatHigh` |

### Contrast

WCAG 2.1 AA: 4.5:1 for text, 3:1 for large text and for non-text UI (icons, rings, focus marks). Every pair the design uses:

| Foreground | Background | Used for | Light | Dark | Needs |
|---|---|---|---:|---:|---:|
| `textPrimary` | `background` | body text | 19.8 | 19.1 | 4.5 |
| `textPrimary` | `surface` | text in grouped rows | 17.9 | 16.7 | 4.5 |
| `textPrimary` | `key` | answer pad labels | 19.8 | 15.5 | 4.5 |
| `textSecondary` | `background` | secondary text | 6.9 | 8.4 | 4.5 |
| `textSecondary` | `surface` | secondary text in rows | 6.3 | 7.3 | 4.5 |
| `textSecondary` | `fill` | chip text | 5.6 | 6.2 | 4.5 |
| `textTertiary` | `background` | chevrons, empty milestone rings (non-text) | 3.6 | 4.2 | 3 |
| `textTertiary` | `surface` | grabber, icons on surface (non-text) | 3.3 | 3.6 | 3 |
| `accent` | `background` | links, current chapter numeral | 7.1 | 7.3 | 4.5 |
| `accent` | `surface` | accent text in rows | 6.4 | 6.4 | 4.5 |
| `accent` | `accentSoft` | icon tiles (non-text) | 6.1 | 5.8 | 3 |
| `onAccent` | `accent` | label on accent fill | 7.1 | 6.8 | 4.5 |
| `background` | `textPrimary` | primary button label (ink fill) | 19.8 | 19.1 | 4.5 |
| `success` | `background` | success icons, correct-answer ring | 5.3 | 9.3 | 3 |
| `onSuccess` | `success` | label on correct-answer button | 5.3 | 8.4 | 4.5 |
| `error` | `background` | error icons, wrong-answer ring | 5.3 | 7.1 | 3 |
| `error` | `errorSoft` | error icon in its circle | 4.5 | 5.5 | 3 |
| `warning` | `warningSoft` | "Needs review" badge | 5.0 | 8.6 | 4.5 |
| `onBoard` | `board` | text on the board (edge) | 16.8 | 17.8 | 4.5 |
| `onBoard` | `boardCenter` | text on the board (center) | 18.3 | 16.3 | 4.5 |
| `onBoardSecondary` | `board` | board labels (edge) | 6.3 | 7.8 | 4.5 |
| `onBoardSecondary` | `boardCenter` | board labels (center) | 6.9 | 7.1 | 4.5 |
| `suitRed` | `cardFace` | red rank and suit | 5.2 | 4.8 | 4.5 |
| `suitBlack` | `cardFace` | black rank and suit | 17.3 | 16.0 | 4.5 |
| `onHit` | `hit` | chart H | 7.8 | 9.1 | 4.5 |
| `onStand` | `stand` | chart S | 9.6 | 9.2 | 4.5 |
| `onDouble` | `double` | chart D / Ds | 8.1 | 9.1 | 4.5 |
| `onSplit` | `split` | chart P | 9.3 | 9.2 | 4.5 |
| `onSurrender` | `surrender` | chart R | 8.7 | 9.1 | 4.5 |
| `onHeatLow` | `heatLow` | heatmap letter, few mistakes | 7.9 | 9.7 | 4.5 |
| `onHeatMedium` | `heatMedium` | heatmap letter, some mistakes | 7.3 | 7.9 | 4.5 |
| `onHeatHigh` | `heatHigh` | heatmap letter, many mistakes | 5.5 | 6.4 | 4.5 |

Notes:
- iOS `secondaryLabel` on white is about 3.5:1, so we use our own `textSecondary` instead.
- Translucent tokens (`boardGrid`, `timerTrack`, `cardEdge`) carry no text.
- Chart cell fills are deliberately close to the sheet behind them (about 1.3:1). The letter carries the meaning, so the fills only need to differ from each other.
- A new color pair needs a row here before it ships. Check it with any WCAG contrast calculator.

## Typography

SF Pro through Dynamic Type text styles. No fixed font sizes for text. SF Pro Rounded is used only on playing cards.

| Role | Style | Notes |
|---|---|---|
| Screen title | system large navigation title | Not restyled |
| Summary title ("Session complete") | `.title` bold | |
| Current chapter title (map) | `.title2` bold | |
| Other chapter titles, sheet titles ("What's the running count?") | `.title3` semibold | |
| Row titles, button labels, "The right play is …" | `.headline` | |
| Body, rules in feedback | `.body`, `.callout` | |
| Secondary lines (milestones, "You chose …") | `.subheadline` | |
| Drill subtitle, board labels, legends, hints | `.footnote` | |
| Week strip day letters | `.caption` | |
| Chapter numerals on the map | 46 pt light, `@ScaledMetric(relativeTo: .largeTitle)` | Current chapter bold in `accent` |
| Accuracy on the summary | 84 pt heavy, `@ScaledMetric(relativeTo: .largeTitle)` | |
| Keypad display | 44 pt bold, `@ScaledMetric(relativeTo: .largeTitle)` | |
| Keypad keys | `.title2` medium | |
| Stat values (summary) | `.title2` bold | |
| Strategy chart cells | `.caption` semibold | Capped at `.xxxLarge`; the chart is a graphic |
| Card rank | SF Pro Rounded heavy, 0.36 × card width | Scales with the card, not with Dynamic Type |

Every number that changes or lines up (counts, timers, percentages, chart cells, stats) uses `.monospacedDigit()`. Signed counts use a real minus sign (U+2212): "+2", "−1", "0".

Dynamic Type behaviour:
- All text scales up to AX5. Layouts wrap; nothing truncates important text.
- At accessibility sizes the answer pad reflows (see Answer pad). Grouped rows stack their trailing content under the title.
- Cards, the board and the chart keep their size. VoiceOver reads them instead (see Accessibility).

## Spacing

A 4 pt base.

| Token | Value | Use |
|---|---|---|
| `xxs` | 4 | Icon to label inside chips, milestone segment gaps |
| `xs` | 8 | Gaps between keys and answer buttons, between chips |
| `s` | 12 | Inside rows and tiles, card to label |
| `m` | 16 | Screen side margin for containers, sheet padding |
| `l` | 20 | Screen side margin for text-led screens (map timeline), large title inset |
| `xl` | 24 | Between sections |
| `xxl` | 32 | Above and below the board's card zones |

Minimum hit target 44 × 44 pt everywhere, including chips that act as buttons and the timeline rows.

## Corner radii

All radii are continuous (`RoundedRectangle(cornerRadius:style: .continuous)`).

| Token | Value | Use |
|---|---|---|
| `radiusXS` | 3 | Strategy chart cells |
| `radiusS` | 6 | Badges, chips, legend tags, summary pills |
| `radiusM` | 12 | Keypad keys, keypad display |
| `radiusL` | 14 | Answer pad buttons, primary and secondary buttons, grouped containers |
| Card | 13 % of card width | Playing cards |
| System | system | Sheets, tab bar, toolbar glass, bottom accessory |

## Playing card

Drawn in SwiftUI (`PlayingCardView`), not images, so it scales and animates.

- **Aspect** 1 : 1.4. **Sizes:** dealer 88 pt wide, player 100 pt, running count drill 156 pt, review strip 44 pt.
- **Face:** `cardFace` fill, `cardEdge` 0.5 pt outline, shadow black 20 % / blur 7 (SwiftUI radius 3.5) / y 2.
  - Top-left: rank in SF Pro Rounded heavy at 0.36 × width, suit symbol at 0.2 × width under it; inset 0.09 × width from the left, 0.08 × width from the top.
  - Bottom-right: one large suit symbol at 0.42 × width, inset 0.1 × width.
  - No mirrored index at the bottom, no pip layout, no court card art.
  - Suit symbols are custom shapes, not emoji or text.
- **Back:** `cardBack` amber fill with white dots (55 % opacity, 2 pt radius, on an 11 pt grid) and a 5 pt `cardFace` border. Used only for face-down cards: the dealer's hole card now, the shoe and discard tray in chapter 3.
- **Layout on the board:** cards sit side by side with a 10 pt gap, no fan and no rotation. The dealer's hole card sits next to the up card.
- Red suits use `suitRed`, black suits `suitBlack`, in both modes.

## Board

The surface of every drill, replacing green felt.

- Radial gradient from `boardCenter` (center at 50 %, 40 %) to `board` at 74 % of the radius, plus the `boardGrid` 24 pt grid.
- Top bar on the board: glass circle buttons (44 pt) for close (`xmark`) and pause (`pause.fill` / `play.fill`), centered title (`.headline`) and subtitle (`.footnote`, `onBoardSecondary`).
- Answer timer under the top bar: 4 pt track (`timerTrack`), fill `onBoard`, shrinks linearly.
- Zone labels "Dealer" and "You" in `.footnote`, `onBoardSecondary`. The hand total ("Soft 17") under the player's cards in `.headline`, shown only at lower difficulty.
- The running count is never on screen during a drill.

## Answer pad (strategy flashcards)

A fixed panel under the board on `background`, separated by a `separator` hairline. All five buttons are always visible, so the layout gives nothing away.

- 6-column grid, `xs` gaps. Row 1: **Hit** and **Stand**, 3 columns each, 60 pt tall, icon left of label, `.headline`. Row 2: **Double**, **Split**, **Surrender**, 2 columns each, 54 pt tall, icon above label, `.subheadline` semibold.
- Style: `key` fill, 1 pt `separator` stroke, `radiusL`, `textPrimary` label. Pressed: scale 0.94.
- Icons: Hit `plus`, Stand `hand.raised`, Double a "2×" glyph in the label font, Split `arrow.triangle.branch`, Surrender `flag`.
- At accessibility sizes: Double and Split take 3 columns each, Surrender the full row.
- **Correct:** the tapped button fills with `success` (label `onSuccess`), the board shows a 5 pt `success` inner frame that fades out over 0.7 s, and the next hand deals in.
- **Wrong:** the tapped button gets a 3 pt inner `error` ring, the correct button a 3 pt inner `success` ring, the others drop to 40 % opacity. The feedback panel rises above the pad.

**Deviations drill:** the same table with a "True count +3" capsule (1 pt `onBoardSecondary` outline) between the dealer's and the player's cards. For a hand of three cards, Double, Split and Surrender are dimmed to 40 % and disabled. An insurance question replaces the pad with two 60 pt buttons, **Take insurance** and **No insurance**. Its feedback panel has the same header and a one-line rule ("Basic strategy says Hit, but at TC ≥ 0 you Stand.") instead of the chart.

### Feedback panel

A rounded panel (sheet material) above the answer pad, over a black 28 % scrim on the board.
- Header: `xmark` in a 36 pt `errorSoft` circle with an `error` icon; "The right play is Double" (`.headline`); "You chose Stand" (`.subheadline`, `textSecondary`).
- Chart fragment: three rows around the hand × dealer 2 to Ace, cells in the action tints. The cell for this hand has a 2 pt `background` gap and a 2 pt `textPrimary` ring, bold, scaled 1.12. Its row and column headers are bold `textPrimary`; the others `textSecondary`.
- Legend under the chart: tinted tags "H hit", "S stand", "D double, else hit", "Ds double, else stand", "P split", "R surrender".
- One-line rule in `.callout` ("Double soft 17 against 3–6, otherwise hit.").
- **Continue** as the primary button.

## Count check sheet and keypad

When the cards stop, a system sheet rises with the custom keypad.
- Title "What's the running count?" (`.title3` semibold, centered).
- Display: 72 pt tall, no fill, 2 pt `textPrimary` underline, value 44 pt bold monospaced. Empty shows "0" in `textSecondary`.
- Keys: 3 × 4 grid (1–9, then "+/−", 0, `delete.left`), `xs` gaps, min height 52 pt, `surface` fill, `radiusM`.
- **OK** is the primary button, disabled (35 % opacity) until a digit is entered.
- A hardware keyboard works: digits, `-` or `+` for the sign, delete, return.
- **Correct:** the sheet goes down, a glass toast shows "Correct, +2" with a `success` checkmark, and dealing continues.
- **Wrong:** the sheet shows an `error` icon in an `errorSoft` circle, "The count was +2" (`.title2` bold), "You said +1", then **Review** (secondary, `list.bullet`) and **Continue** (primary). Review adds a horizontal strip of every card dealt (44 pt cards) with its Hi-Lo value (`.caption`, `textSecondary`) and the running count after it (`.subheadline` bold) under each, plus the legend "2–6 count +1, 7–9 count 0, 10–Ace count −1".

## Buttons

| Kind | Look | Use |
|---|---|---|
| Primary | `textPrimary` fill, `background` label, `.headline`, min height 50, `radiusL` | Continue, OK, Practice |
| Secondary | `fill` fill, `textPrimary` label, same size | Review, "Practice these mistakes" |
| Toolbar | system glass (`.buttonStyle(.glass)`), 44 pt circles for icons | Settings, close, pause |
| Toolbar prominent | `.buttonStyle(.glassProminent)` tinted `textPrimary` | Done on the summary |
| Link | `accent` text, at least 44 pt hit area | "Take the test to skip", "Review" on the map |

## Screens

### Learn (chapter map)
- Large title "Learn", settings (`gearshape`) in the toolbar.
- Streak: "12-day streak" (`.title3`) with a line on the right in `textSecondary`, then a 7-day strip: 30 pt cells, radius 7, practised days `textPrimary`, other days `surface` with a `separator` stroke, today with a 2 pt `accent` ring and a 2 pt gap.
- Timeline: each chapter is a row with its numeral on the left and a `separator` line above. The current chapter is expanded: title, five milestone segments (6 pt tall, radius 2, `accent` filled, half filled while in progress), and the milestone list (`checkmark` in `accent` for done, a half-filled ring for the current one, an empty `textTertiary` ring for the rest). A passed chapter shows "Passed" and, if needed, the "Needs review" badge. Locked chapters use `textSecondary` and show "Take the test to skip" as a link.
- **Continue** lives in the tab view's bottom accessory (`tabViewBottomAccessory`, iOS 26): a 44 pt `textPrimary` circle with `play.fill`, "Continue" (`.headline`) and where it resumes (`.footnote`).

### Strategy flashcard and running count drill
Full-screen covers over the tab bar: board, top bar and timer as above. Flashcard: dealer zone at the top, player zone in the middle, answer pad at the bottom. Running count: one card at a time in the center (156 pt), the hint "The count is never shown. A check comes at a random moment." at the bottom until the first check.

### Stats
- Large title "Stats", settings in the toolbar; before the first session a `ContentUnavailableView`.
- Progress: a segmented picker of the chapters, three stat tiles (accuracy, average answer time, answers in the last 30 days), then two Swift Charts in `accent`: accuracy per day (line and points, 0–100 %) and average answer time per day (bars). Every point reads its day and value in VoiceOver.
- Practice calendar: stat tiles (current streak, longest streak, days practised), the month with chevron buttons to earlier months, practised days as `accent` circles with an `onAccent` number, today with a 2 pt `accent` ring.
- Strategy mistakes: a segmented picker (hard, soft, pairs), the heatmap with the chart fragment's grid and letters in the heat ramp (see Mistake heatmap), the heat legend, the action legend, and "Most missed": the three hands with the highest error rate and their right play as an action tag. A cell reads as "Hard 16 against 10: stand, 3 of 10 wrong".

### Session summary
- Toolbar: Done (prominent). Title "Session complete", then the drill and its settings in `textSecondary`.
- Accuracy as the 84 pt numeral with "Accuracy" and "18 of 20 hands" under it.
- Three stats (average answer time, hands or cards seen, best streak) in columns with a 2 pt `textPrimary` rule on top.
- Rows with 34 pt icon tiles (`accentSoft` / `accent`): difficulty change (`arrow.up`, `arrow.down` or `equal`) with "Based on your last 20 answers", and the milestone with a 6 pt progress bar.
- "Mistakes to review": one row per mistake. Strategy mistakes show "You" and "Right" as action pills in the action tints; count mistakes show "You said +4, the count was +5". Then "Practice these mistakes" (secondary). A session without mistakes shows "Clean session. Nothing to review."

## Liquid Glass

Use the system materials and controls; do not imitate them.
- Tab bar, navigation toolbars, bottom accessory, sheets: system.
- Board top bar buttons: `.buttonStyle(.glass)` with `.buttonBorderShape(.circle)`.
- Toasts: a capsule with `.glassEffect(in: .capsule)`.
- No glass on cards, the board, the answer pad, the keypad keys or the chart.

## Iconography

SF Symbols only, in the weight of the text next to them.

| Where | Symbol |
|---|---|
| Tabs | `graduationcap`, `target`, `waveform`, `chart.bar.xaxis`, `books.vertical` |
| Toolbar | `gearshape`, `xmark`, `pause.fill`, `play.fill` |
| Answers | `plus`, `hand.raised`, `arrow.triangle.branch`, `flag` (Double: "2×" glyph) |
| Keypad | `delete.left` |
| States | `checkmark`, `xmark`, `chevron.right`, `list.bullet` |
| Summary | `arrow.up`, `arrow.down`, `equal`, `target` |

## Haptics

Through `.sensoryFeedback`, and only when haptics are on in Settings.

| Event | Feedback |
|---|---|
| Correct flashcard answer | `.impact(weight: .light)` |
| Wrong answer (flashcard or count) | `.error` |
| Answer timer runs out | `.warning` |
| Cards stop for a count check | `.impact(flexibility: .soft)` |
| Keypad key | `.selection` |
| Correct count | `.success` |
| Difficulty goes up or down (summary appears) | `.levelChange` |
| Milestone completed | `.success` |
| Exam passed | `.success` |
| Exam "Not yet" | `.warning` |

Plain taps on buttons and tabs get no extra haptic beyond the system's own.

## Motion

Springs everywhere except the timer, which is linear because it shows time.

| What | Animation |
|---|---|
| Default UI state change | `.spring(duration: 0.35, bounce: 0.15)` |
| Hand dealt (flashcard) | each card from 46 pt above, rotated −8°, `.spring(duration: 0.42, bounce: 0.2)`, 80 ms stagger |
| Count drill card | new card in from the right (+20 % of width, 7°), previous card out to the left (−170 %, −10°), `.spring(duration: 0.34, bounce: 0.15)` |
| Feedback panel | up 24 pt and fade in, `.spring(duration: 0.42, bounce: 0.12)` |
| Correct frame flash | 0.7 s ease-out, opacity only |
| Toast | down from above, `.spring(duration: 0.45, bounce: 0.25)`, stays 1.8 s |
| Answer timer | `.linear` over the answer time |
| Card turned over (hole card reveal) | turns edge-on with `.easeIn(duration: 0.15)`, switches sides, lands with `.spring(duration: 0.3, bounce: 0.15)` |
| Screen changes | system push, sheet and full-screen cover transitions |

**Reduce Motion** (`accessibilityReduceMotion`): no movement or rotation. Cards, the feedback panel and toasts cross-fade in place (`.easeInOut(duration: 0.25)`), a card turning over cross-fades between its sides, and the hand deals without the stagger. The timer bar and the correct frame flash stay, since they carry information and do not move. Drill pace is not changed.

## Accessibility

- Hit targets at least 44 × 44 pt.
- Contrast as in the table above. Increase Contrast variants of the tokens can come in Stage 9.
- VoiceOver: a card reads as "Ace of spades", a face-down card as "Face-down card". When the hand total is hidden at higher difficulty, VoiceOver does not read it either. The running count is never exposed to VoiceOver during a drill. Chart cells read as "Soft 17 against 5: double". Answer buttons read their action.
- Dynamic Type and Reduce Motion as described above.
- Color is never the only signal: letters in the chart, labels on buttons, icons on states.
