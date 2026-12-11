import BlackjackCore
import Foundation
import TrainingKit

// Names, icons and level descriptions of the drills, from TrainingKit's ladders.

extension DrillKind {
    var title: String {
        switch self {
        case .rulesQuiz: String(localized: "Rules quiz", comment: "Drill name")
        case .strategyFlashcards: String(localized: "Strategy flashcards", comment: "Drill name")
        case .hiLoValues: String(localized: "Card values", comment: "Drill name: the counting tag of each card")
        case .runningCount: String(localized: "Running count", comment: "Drill name")
        case .deckCountdown: String(localized: "Deck countdown", comment: "Drill name: count a whole deck")
        case .decksRemaining:
            String(localized: "Decks remaining", comment: "Drill name: judge decks left from the discard tray")
        case .trueCount: String(localized: "True count", comment: "Drill name")
        case .betting: String(localized: "Betting", comment: "Drill name: bet from the true count")
        case .countToBet: String(localized: "Count to bet", comment: "Drill name: the chained flow from cards to bet")
        case .deviations: String(localized: "Deviations", comment: "Drill name: plays that change with the count")
        case .casinoTable: String(localized: "Casino table", comment: "Drill name: bet, play and count at a table")
        }
    }

    var summary: String {
        switch self {
        case .rulesQuiz:
            String(localized: "Totals, blackjack, who wins and what the dealer does.", comment: "Drill description")
        case .strategyFlashcards:
            String(
                localized: "A hand against the dealer's card: pick the basic strategy play.",
                comment: "Drill description")
        case .hiLoValues:
            String(localized: "One card at a time: give its count value.", comment: "Drill description")
        case .runningCount:
            String(
                localized: "Cards keep coming; at a random moment, give the running count.",
                comment: "Drill description")
        case .deckCountdown:
            String(localized: "Flip a whole deck against the clock, then give the count.", comment: "Drill description")
        case .decksRemaining:
            String(localized: "Read the discard tray: how many decks are left?", comment: "Drill description")
        case .trueCount:
            String(
                localized: "Divide the running count by the decks remaining and round down.",
                comment: "Drill description")
        case .betting:
            String(localized: "A true count: pick the bet from your bet ramp.", comment: "Drill description")
        case .countToBet:
            String(
                localized: "A round of cards, then count, decks, true count and bet in one flow.",
                comment: "Drill description")
        case .deviations:
            String(
                localized: "A hand and a true count: stick to basic strategy or deviate.", comment: "Drill description")
        case .casinoTable:
            String(
                localized: "Bet, play and keep the count at a table with other players.",
                comment: "Drill description")
        }
    }

    var systemImage: String {
        switch self {
        case .rulesQuiz: "questionmark.bubble"
        case .strategyFlashcards: "rectangle.on.rectangle"
        case .hiLoValues: "plus.forwardslash.minus"
        case .runningCount: "rectangle.stack"
        case .deckCountdown: "timer"
        case .decksRemaining: "tray.full"
        case .trueCount: "divide"
        case .betting: "circle.circle"
        case .countToBet: "arrow.triangle.turn.up.right.diamond"
        case .deviations: "arrow.triangle.swap"
        case .casinoTable: "person.3"
        }
    }

    /// What one question is called in the summary: "18 of 20 hands".
    func answeredCount(_ correct: Int, of total: Int) -> String {
        switch self {
        case .strategyFlashcards, .deviations:
            String(localized: "\(correct) of \(total) hands", comment: "Session summary under the accuracy")
        case .hiLoValues:
            String(localized: "\(correct) of \(total) cards", comment: "Session summary under the accuracy")
        case .runningCount:
            String(localized: "\(correct) of \(total) count checks", comment: "Session summary under the accuracy")
        case .rulesQuiz, .deckCountdown, .decksRemaining, .trueCount:
            String(localized: "\(correct) of \(total) questions", comment: "Session summary under the accuracy")
        case .betting:
            String(localized: "\(correct) of \(total) bets", comment: "Session summary under the accuracy")
        case .countToBet, .casinoTable:
            String(localized: "\(correct) of \(total) answers", comment: "Session summary under the accuracy")
        }
    }

    /// The level in words: what the user notices at it.
    func levelDescription(_ level: Int) -> String {
        let level = min(max(level, 1), levelCount)
        switch self {
        case .rulesQuiz:
            return switch level {
            case 1: String(localized: "Hard totals", comment: "Rules quiz level")
            case 2: String(localized: "Totals, blackjack and bust", comment: "Rules quiz level")
            case 3: String(localized: "Totals and who wins", comment: "Rules quiz level")
            default: String(localized: "Every rules topic", comment: "Rules quiz level")
            }
        case .strategyFlashcards:
            let step = StrategyFlashcardsDrill.ladder[level - 1]
            return Self.handLevelDescription(step.timeLimit, showsTotal: step.showsTotal)
        case .deviations:
            let step = DeviationsDrill.ladder[level - 1]
            return Self.handLevelDescription(step.timeLimit, showsTotal: step.showsTotal)
        case .hiLoValues:
            let seconds = formattedSeconds(CardValuesDrill.ladder[level - 1])
            return String(localized: "\(seconds) s per card", comment: "Card values level, e.g. '2 s per card'")
        case .runningCount:
            let step = RunningCountDrill.ladder[level - 1]
            let seconds = formattedSeconds(step.pace)
            if let players = step.tablePlayers {
                return String(
                    localized: "Table view: dealer and \(players) players, a card every \(seconds) s",
                    comment: "Running count level, e.g. 'Table view: dealer and 3 players, a card every 0.8 s'")
            }
            if step.groupSize.upperBound == 1 {
                return String(
                    localized: "A card every \(seconds) s", comment: "Running count level, e.g. 'A card every 1.5 s'")
            }
            return String(
                localized: "Groups of \(step.groupSize.lowerBound)–\(step.groupSize.upperBound) every \(seconds) s",
                comment: "Running count level, e.g. 'Groups of 2–4 every 0.8 s'")
        case .deckCountdown:
            let step = DeckCountdownDrill.ladder[level - 1]
            let seconds = formattedSeconds(step.timeLimit)
            return step.hidesCard
                ? String(localized: "\(seconds) s per deck, one card hidden", comment: "Deck countdown level")
                : String(localized: "\(seconds) s per deck", comment: "Deck countdown level, e.g. '45 s per deck'")
        case .decksRemaining:
            let step = DecksRemainingDrill.ladder[level - 1]
            let seconds = formattedSeconds(step.timeLimit)
            return step.showsMarks
                ? String(
                    localized: "\(seconds) s, tray with deck marks",
                    comment: "Decks remaining level, e.g. '6 s, tray with deck marks'")
                : String(localized: "\(seconds) s, by eye", comment: "Decks remaining level, e.g. '4 s, by eye'")
        case .trueCount:
            let step = TrueCountDrill.ladder[level - 1]
            let seconds = formattedSeconds(step.timeLimit)
            switch step.decks {
            case .number:
                return step.allowsNegative
                    ? String(
                        localized: "\(seconds) s, decks given, negative counts too",
                        comment: "True count level, e.g. '7 s, decks given, negative counts too'")
                    : String(
                        localized: "\(seconds) s, decks given", comment: "True count level, e.g. '10 s, decks given'")
            case .tray(let marks):
                return marks
                    ? String(
                        localized: "\(seconds) s, tray with deck marks",
                        comment: "Decks remaining level, e.g. '6 s, tray with deck marks'")
                    : String(localized: "\(seconds) s, by eye", comment: "Decks remaining level, e.g. '4 s, by eye'")
            }
        case .betting:
            let step = BettingDrill.ladder[level - 1]
            guard let limit = step.timeLimit else {
                return String(localized: "Ramp shown, no time limit", comment: "Betting level")
            }
            let seconds = formattedSeconds(limit)
            return String(localized: "\(seconds) s per bet", comment: "Betting level, e.g. '5 s per bet'")
        case .countToBet:
            let step = CountToBetDrill.ladder[level - 1]
            return String(
                localized:
                    "\(step.cardsPerRound.lowerBound)–\(step.cardsPerRound.upperBound) cards, one every \(formattedSeconds(step.pace)) s; \(formattedSeconds(step.stepTimeLimit)) s per step",
                comment: "Count to bet level, e.g. '6–10 cards, one every 0.75 s; 5 s per step'")
        case .casinoTable:
            let step = CasinoTableDrill.ladder[level - 1]
            guard let limit = step.timeLimit else {
                return String(
                    localized: "Table of \(step.players + 1), no time limit, hints",
                    comment:
                        "Casino table level: the user and the other players, e.g. 'Table of 2, no time limit, hints'")
            }
            let seconds = formattedSeconds(limit)
            return switch step.feedback {
            case .immediate:
                String(
                    localized: "Table of \(step.players + 1), \(seconds) s per decision, hints",
                    comment: "Casino table level, e.g. 'Table of 3, 10 s per decision, hints'")
            case .afterRound:
                String(
                    localized: "Table of \(step.players + 1), \(seconds) s per decision, feedback after the round",
                    comment: "Casino table level, e.g. 'Table of 4, 7 s per decision, feedback after the round'")
            case .afterSession:
                String(
                    localized: "Table of \(step.players + 1), \(seconds) s per decision, feedback at the end",
                    comment: "Casino table level, e.g. 'Table of 6, 4 s per decision, feedback at the end'")
            }
        }
    }
}

extension DrillKind {
    fileprivate static func handLevelDescription(_ timeLimit: Duration, showsTotal: Bool) -> String {
        let seconds = formattedSeconds(timeLimit)
        return showsTotal
            ? String(
                localized: "\(seconds) s per hand, total shown",
                comment: "Flashcards level, e.g. '7 s per hand, total shown'")
            : String(localized: "\(seconds) s per hand", comment: "Flashcards level, e.g. '5 s per hand'")
    }
}

extension StrategySituation.Category {
    var title: String {
        switch self {
        case .hard: String(localized: "Hard hands", comment: "Flashcard category")
        case .soft: String(localized: "Soft hands", comment: "Flashcard category")
        case .pairs: String(localized: "Pairs", comment: "Flashcard category")
        case .surrender: String(localized: "Surrender", comment: "Flashcard category")
        }
    }
}

extension Chapter {
    /// The chapter's title from the String Catalog (the JSON holds the key).
    var localizedTitle: String {
        String(localized: String.LocalizationValue(title))
    }
}

extension Milestone {
    var localizedTitle: String {
        String(localized: String.LocalizationValue(title))
    }
}
