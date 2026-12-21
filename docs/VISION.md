# Vision

## In short

Blackjack Trainer is a native iOS app that teaches people to play blackjack as well as possible. It rests on two pillars:

1. **Basic strategy** — the right decision (hit, stand, double, split, surrender) for every combination of the player's hand and the dealer's up card.
2. **Card counting** — Hi-Lo first. The app is built so that more systems (KO, Hi-Opt II, Omega II, Wong Halves, …) can be added later as new definitions, without rewriting code.

The user moves from short lessons, through fast drills (cards dealt one by one with a count check at a random moment, strategy flashcards, an interactive strategy chart), to a simulated casino table. At the table both pillars meet: at a high enough true count, the best decision changes (deviations).

The app is in English and ready for Polish to be added easily. Progress and statistics are stored locally on the device.

## The differentiator: hands-free voice training (later stage)

A voice mode for training without looking at the screen — on a bike, on a walk. It works with the phone locked, through the speaker or headphones. It builds on an existing, tested prototype using ChatGPT Realtime: the assistant reads cards, asks for the count, quizzes strategy and explains decisions. Every card, correct answer and score comes from the app's engine through function calls, so the assistant cannot miscount or invent data, and it is restricted to blackjack topics.

## Principles

- **One engine, many presentations.** Game, counting and drill logic is separate from the UI. The same engine drives the visual mode and the voice mode.
- **Native and polished.** Newest iOS conventions, native components, smooth animations, haptics, accessibility.
- **Learning that adapts.** Few big chapters; inside each one the app raises or lowers difficulty on its own.
- **Correctness first.** Strategy charts and indices come from published references and are covered by tests.

## Not in scope

- Real-money play or any gambling feature.
- Accounts, sign-in, cloud sync (local data only for now).
- Multiplayer.

## Users

- **Beginner** — knows the game loosely, wants to stop losing to bad decisions. Starts with the introduction (chapter 0), then chapter 1.
- **Aspiring counter** — knows basic strategy, wants to learn counting. Uses the test-out to jump ahead.
- **On the go** — wants to keep practising when the screen is not an option (voice mode).
