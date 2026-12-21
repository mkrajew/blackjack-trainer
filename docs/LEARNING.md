# Learning design

How the app teaches, and what the user sees on each screen.

## Structure

Learning is an **introduction and a path of five big chapters**. The introduction (chapter 0, "The game") is for players who have never played blackjack: guided rounds at a table, see below. The next chapter unlocks when the previous one is passed. Inside a chapter there are no small levels to click through: **the app adapts difficulty on its own**.

| # | Chapter | Covers | How difficulty grows |
|---|---|---|---|
| 0 | **The game** | What blackjack is, a round from deal to payout, card values, soft and hard hands, every move, the dealer's rules, other players at the table | Guided rounds one after the other, then free rounds; no drills, no exam |
| 1 | **Basic Strategy** | Hard hands, soft hands, pairs, surrender | Hard hands first; soft hands, then pairs are added as mastery grows. Less time per answer. Missed situations come back more often. |
| 2 | **Running Count** | Hi-Lo card values, continuous counting | Single cards → faster pace → groups of 2–4 cards → full-deck countdown on time → table with several players |
| 3 | **True Count & Betting** | Converting to true count, estimating decks remaining, bet sizing; lesson "When counting makes sense" | From given numbers to estimating by eye from the discard tray; then everything in one flow |
| 4 | **Deviations** | Illustrious 18 and Fab 4 (Hi-Lo) | Most valuable deviations first (insurance, 16 vs 10), then the rest |
| 5 | **Casino Table** | Full game combining all skills | More players, casino pace, fewer hints, feedback delayed to end of round/shoe |

### Adaptive difficulty

- Each drill has **difficulty parameters** (pace, group size, hand types, time limit, number of players, hints on/off).
- A shared **adaptive controller** looks at recent answers (e.g. last 20): above ~90 % accuracy it raises difficulty, below ~70 % it eases off. Simple rules, no ML.
- Thresholds are tuning values, kept in one place.

### Milestones, exams, test-out

- A chapter shows **milestones** on its progress bar, e.g. "Hard hands ✓ · Soft hands ✓ · Pairs …", so progress inside a big chapter stays visible.
- A chapter ends with an **exam** under fixed, demanding conditions. Passing it unlocks the next chapter.
- A user who already knows the material can take the **test-out** (the same exam) without doing the chapter.
- A chapter not practised for a while, or where accuracy dropped, is marked **"needs review"**.

### Other ways to learn

- **Practice** — any drill from unlocked chapters, with custom settings.
- **Library** — every lesson, interactive strategy charts, glossary.
- Light gamification only: day streak and progress on the map. No points or leagues.

## Lessons

Every chapter opens with a short lesson; a lesson can also appear inside a chapter (e.g. "When counting makes sense" in chapter 3).

- **Story-like cards** swiped sideways, 5–8 cards, dots at the top. One idea per card: short text + illustration or animation.
- **Interactive demos** built on the real engine (real simulations, not made-up numbers).
- A **check question** every few cards, not graded — it makes the user stop and think.
- A **summary card** at the end that works as a cheat sheet.
- 2–3 minutes in total.

**Implementation:** lessons are data (JSON) made of blocks: `text`, `image`, `animation`, `interactive` (id of a demo component), `question`, `summary`. One generic `LessonView` renders any lesson. Text goes through the String Catalog. Interactive demos are SwiftUI components backed by `BlackjackCore`. Later, lesson content can also serve as source material for the voice coach.

### Example: "When counting makes sense" (chapter 3, right after true count is introduced)

1. **Why counting works** — the count tracks what is *left* in the shoe. Many tens and aces left → player edge (3:2 blackjacks, successful doubles, dealer busts). Works only if played cards stay out of play.
2. **Shoe and cut card** — animation: 6-deck shoe, cut card at ~75 %, played cards go to the discard tray, reshuffle resets the count.
3. **Interactive: shoe vs continuous shuffling machine (CSM)** — the engine simulates 100 rounds both ways; a chart of true count per round: with a shoe TC sometimes climbs to +3/+4 and more, with a CSM it stays around 0. "Simulate again" button.
4. **Spotting a machine at the table** — CSM: dealer puts used cards back into the machine after the round, discard tray does not grow. Batch shuffler: two sets of cards alternate, discard tray grows normally — counting works.
5. **Interactive: penetration** — slider moves the cut card 50 % → 85 %; next to it, the share of rounds with TC ≥ +2.
6. **Number of decks** — the same running count +6 means TC +6 with 1 deck left and TC +1 with 6 decks left.
7. **Check questions** — CSM table, does counting help? (No.) 6 decks / 75 % vs 8 decks / 60 %? (The first.) What still works at a CSM table? (Basic strategy.)
8. **Summary — a good table to count:** shoe or hand shuffle (no CSM) · penetration ≈ 75 %+ · fewer decks · blackjack pays 3:2 (avoid 6:5) · good rules (dealer stands on soft 17, double after split).

## Screens

### Home (map)

Vertical path with the introduction (numeral 0, its guided rounds listed with ticks and a "skip" link) and the five chapters. Each has a progress ring and its milestones. The current chapter is highlighted; locked ones are dimmed with "Take the test to skip". Day streak at the top, a big **Continue** button that resumes exactly where the user stopped, at the current difficulty.

Main navigation (tabs): **Learn** (map) · **Practice** · **Charts** (the basic strategy tables: hard hands, soft hands, pairs, for the table rules in Settings) · **Stats** · **Library**. Settings behind a gear icon. The Voice tab is out of the bar until the voice stage; `VoiceView` stays in the code.

### Chapter 0 — the game (guided rounds)

A beginner learns by playing, not by reading (D23). Each step is one round at the casino table with the engine's real cards, and a **coach note** over the table explains what is happening at the moment it matters. The total of the user's hand (with Soft/Hard) is always shown under the cards.

1. **Your first hand** — you play against the dealer; face cards count 10; get closer to 21; stand; the dealer draws to 16 and stops from 17. 2. **A tie: push** — the bet stays, nobody wins. 3. **Hit** — take cards until you stop. 4. **Going over 21** — bust. 5. **Soft hands and the ace** — soft 17 turns into hard 17. 6. **Blackjack** — pays 3 to 2. 7. **21 is not always blackjack** — 21 in three cards pays 1 to 1; only ace and ten on the first two cards is a blackjack, which beats any other 21 (a dealer blackjack beats a three-card 21; two three-card 21s tie). 8. **Double down.** 9. **Split a pair** — the pair is parted first, then each hand gets its cards one at a time. 10. **Surrender.** 11. **The dealer and soft 17** — the dealer stands on every 17, soft ones too. 12. **Insurance** — one lesson of three rounds: (a) the dealer has a blackjack: a side bet of half the bet (1 more chip) pays 2 to 1 and cancels the loss of the hand, −2 + 2 = 0, break even; (b) no blackjack and the hand wins: the insurance chip is lost, +2 − 1 = +1; (c) no blackjack and the hand loses: −2 − 1 = −3. Insurance only breaks even at 1 dealer blackjack in 3, which is more than it happens, so the advice is to skip it. The coach adds up the round in each case, the table shows the round's total (up, down or even) once the chips have moved, and the subtitle keeps the running total of the lesson. 13. **Other players** — three players at the table; they play their own hands and do not change yours. 14. **Play on your own** — three rounds without hints.

- The first move of a guided round can be narrowed to the one being taught (the other buttons are dimmed); afterwards every move the rules allow is open. Mistakes are not graded: the round simply ends the way the cards fall, and the coach says why.
- Insurance, if offered, is explained in one sentence with "No" as the advice for now.
- Always standard rules (D9), whatever the settings.
- Finishing a round opens the next one at once, without a trip to the Learn map; the last one ends with Done.
- Playing every round to its end passes the chapter and opens chapter 1. It can be skipped at first launch or from the Learn map.
- **Rulebook:** the old chapter 1 lessons "Rules of the game" and "Your moves" (which now has a page on insurance, with the push case and a note on the hole card) live here as optional reference, on the map and always in the Library. They are never required.

### Chapter 1 — strategy flashcards

- Dealer up card at the top, the player's two cards at the bottom. At lower difficulty the hand total is shown under the cards (e.g. "Soft 17"); at higher difficulty it is hidden.
- A fixed row of buttons: **Hit · Stand · Double · Split · Surrender**. All always visible so the layout gives nothing away. A thin bar counts down the answer time.
- **Correct:** green flash, light haptic, next hand animates in.
- **Wrong:** red highlight, the correct button marked, a fragment of the strategy chart with the cell highlighted, one-line rule (e.g. "Stand on 12–16 vs dealer 2–6, except 12 vs 2 and 3"), **Continue**.
- Missed situations come back more often (~340 situations: hard, soft, pairs; each has its own mastery level).

### Chapter 2 — running count

- The drill board (see [DESIGN.md](DESIGN.md)), cards appear one by one in the centre; the previous one slides away. **The running count is never shown.**
- At a **random moment** the cards stop: "What's the running count?" with a custom numeric keypad (±, digits, delete, OK).
- **Correct:** play continues smoothly. **Wrong:** correct value and a **Review** button showing the strip of all cards with the running count under each, so the user sees where they slipped.
- Progression: faster pace → groups of 2–4 cards (cancellation) → **full-deck countdown** with a timer (harder variant: one card hidden, guess its group from the final count) → **table view** with dealer and several players at casino pace, question after one or more rounds.

### Chapter 3 — true count and betting

- Shows the running count and a visual of the discard tray next to the shoe. The user estimates decks remaining (half-deck steps), then gives the true count.
- Betting drill: given a true count, choose the bet by tapping chips (bet ramp from settings).
- Higher difficulty chains it: cards are dealt → count → estimate decks → true count → bet. After a mistake the full calculation is shown.
- True count convention: see [DECISIONS.md](DECISIONS.md).
- Levels, the bet ramp, milestones and the exam: D20 in [DECISIONS.md](DECISIONS.md). In the chained flow each step is graded on its own, against the user's earlier answers.

### Chapter 4 — deviations

Like chapter 1 flashcards, plus a true count badge above the cards (e.g. "TC +3"). Feedback explains the difference: "Basic strategy says Hit, but at TC ≥ 0 you Stand".

### Chapter 5 — casino table

Full game: betting spot with chips, the player's hand(s) including splits, the dealer, a few virtual players who play basic strategy. The user bets, plays and counts the whole time. Now and then an overlay keypad asks for the running or true count. Lower difficulty: mistakes flagged immediately with a short message; higher: after the round or the shoe. Session summary: count accuracy, wrong decisions, wrong bets — each can be replayed.
- Levels, the exam and milestones: D22 in [DECISIONS.md](DECISIONS.md).

### Exam

Start screen states the conditions (e.g. "50 hands, 95 % accuracy, max 3 s per decision" or "Full-deck countdown under 30 s with the correct result"). No hints or feedback during the exam. Result: **Passed** or **Not yet** with what to improve and a way back to training.

### Session summary

After every session: accuracy, average answer time, difficulty change (e.g. "Pace increased to 0.7 s per card"), milestone progress, list of mistakes to review.

### Practice

List of drills from unlocked chapters. Choosing one opens a settings sheet (pace, group size, number of decks, rules) and a start button.

### Stats

Accuracy and answer time over days per chapter (Swift Charts), streak calendar, and a **strategy chart heatmap**: the chart coloured by how often the user gets each situation wrong.

### Library

All lessons seen so far, interactive strategy charts for the selected rules, glossary.

### Settings and first launch

- Settings: game rules (decks, dealer hits/stands soft 17, double after split, surrender, blackjack payout), counting system (Hi-Lo at start), penetration, haptics; later voice.
- First launch: a few screens explaining what the app teaches, then the level question: **"I'm new to blackjack"** starts the introduction, **"I know how to play"** skips it and starts chapter 1, **"I know basic strategy"** skips it and offers the chapter 1 test-out.

## Voice mode (later stage)

Session types:
1. **Counting** — the assistant reads cards by rank only, no suits ("seven… king… four…"), and asks "What's the count?" at a random moment every 10–20 cards.
2. **Strategy quiz** — "You have soft 18, dealer shows 9." → the user says "hit". Short explanation after a mistake.
3. **Mixed** — counting interleaved with strategy questions.
4. **Ask the coach** — free questions about theory.

Voice commands: "pause", "repeat", "slower", "faster", "stop". End-of-session summary, results saved to stats. Uses unlocked chapters and the same adaptive difficulty.

The assistant gets functions such as `start_drill`, `next_cards`, `submit_count`, `next_strategy_question`, `submit_decision`, `get_stats`, `end_session`, all backed by `TrainingKit`. Until this stage there is no Voice tab (the Charts tab took its place in the bar).
