import BlackjackCore
import Foundation
import TrainingKit

// Words for the casino table's questions, answers and feedback (D22). Every value comes from the engine's feedback;
// these only put it into words.

extension CasinoTableDrill.Kind {
    var title: String {
        switch self {
        case .bet: String(localized: "Bets", comment: "Casino table: one kind of answer")
        case .insurance: String(localized: "Insurance", comment: "Casino table: one kind of answer")
        case .play: String(localized: "Plays", comment: "Casino table: one kind of answer")
        case .runningCount: String(localized: "Running count checks", comment: "Casino table: one kind of answer")
        case .trueCount: String(localized: "True count checks", comment: "Casino table: one kind of answer")
        }
    }

    var systemImage: String {
        switch self {
        case .bet: "circle.circle"
        case .insurance: "shield"
        case .play: "hand.raised"
        case .runningCount: "number"
        case .trueCount: "divide"
        }
    }
}

extension CasinoTableDrill.Answer {
    /// The answer in a word or two: "4 units", "Stand", "Take insurance", "+3".
    var short: String {
        switch self {
        case .bet(let units): unitsText(units)
        case .insurance(true): String(localized: "Take insurance", comment: "Deviations answer")
        case .insurance(false): String(localized: "No insurance", comment: "Deviations answer")
        case .play(let action): action.title
        case .count(let count): formattedCount(count)
        }
    }

    var action: PlayerAction? {
        if case .play(let action) = self { action } else { nil }
    }

    /// The feedback title when this is the right answer.
    var verdict: String {
        switch self {
        case .bet(let units):
            String(localized: "Bet \(unitsText(units))", comment: "Casino table feedback title, e.g. 'Bet 4 units'")
        case .play(let action):
            String(
                localized: "The right play is \(action.title)",
                comment: "Feedback panel title, e.g. 'The right play is Double'")
        case .insurance(true):
            String(localized: "Take the insurance", comment: "Feedback panel title")
        case .insurance(false):
            String(localized: "Don't take insurance", comment: "Feedback panel title")
        case .count(let count):
            String(
                localized: "The count was \(formattedCount(count))",
                comment: "Casino table feedback title after a count check, e.g. 'The count was +4'")
        }
    }

    /// The feedback line about what the user answered.
    var chosen: String {
        switch self {
        case .bet(let units):
            String(localized: "You bet \(unitsText(units))", comment: "Casino table feedback, e.g. 'You bet 2 units'")
        case .play(let action):
            String(localized: "You chose \(action.title)", comment: "Feedback panel, e.g. 'You chose Stand'")
        case .insurance(true):
            String(localized: "You took insurance", comment: "Feedback panel")
        case .insurance(false):
            String(localized: "You declined insurance", comment: "Feedback panel")
        case .count(let count):
            String(localized: "You said \(formattedCount(count))", comment: "Casino table feedback, e.g. 'You said +3'")
        }
    }
}

extension CasinoTableDrill.Question {
    /// What is asked, as a sheet or prompt title.
    var prompt: String {
        switch kind {
        case .bet: String(localized: "Place your bet", comment: "Casino table prompt before the deal")
        case .insurance: String(localized: "Insurance?", comment: "Casino table prompt when the dealer shows an ace")
        case .play: String(localized: "Your play", comment: "Casino table prompt on the user's turn")
        case .runningCount: String(localized: "What's the running count?", comment: "Count check sheet title")
        case .trueCount: String(localized: "What's the true count?", comment: "Casino table count check title")
        }
    }

    /// The situation in one line, for the list of mistakes: "Round 4: Hard 16 against 10".
    var situation: String {
        switch kind {
        case .bet:
            String(localized: "Round \(round): the bet", comment: "A casino table mistake, e.g. 'Round 3: the bet'")
        case .insurance:
            String(localized: "Round \(round): insurance", comment: "A casino table mistake, e.g. 'Round 5: insurance'")
        case .play:
            if let turn {
                String(
                    localized: "Round \(round): \(turn.hand.outcomeTitle) against \(turn.dealerUpCard.rank.symbol)",
                    comment: "A casino table mistake, e.g. 'Round 4: Hard 16 against 10'")
            } else {
                String(localized: "Round \(round): a play", comment: "A casino table mistake")
            }
        case .runningCount:
            String(
                localized: "Round \(round): running count check",
                comment: "A casino table mistake, e.g. 'Round 6: running count check'")
        case .trueCount:
            String(
                localized: "Round \(round): true count check",
                comment: "A casino table mistake, e.g. 'Round 6: true count check'")
        }
    }

    /// The decks a player judges from the tray at this moment, in half-deck steps.
    var decksRemaining: Double {
        TrueCount.estimatedDecksRemaining(cardsRemaining: table.tray.cardsRemaining)
    }

    /// Why the right answer is right, from the engine's feedback.
    func explanation(_ feedback: CasinoTableDrill.Feedback) -> String {
        let trueCount = formattedCount(Double(feedback.trueCount))
        switch feedback.answer {
        case .bet(let units):
            return String(
                localized: "At TC \(trueCount) your bet ramp says \(unitsText(units)).",
                comment: "Casino table feedback, e.g. 'At TC +3 your bet ramp says 4 units.'")
        case .insurance(true):
            return String(
                localized: "At TC \(trueCount) insurance pays: take it.",
                comment: "Casino table feedback; the argument is a true count")
        case .insurance(false):
            return String(
                localized: "At TC \(trueCount) insurance loses: decline it.",
                comment: "Casino table feedback; the argument is a true count")
        case .play(let action):
            if let advice = feedback.advice, advice.isDeviation {
                return String(
                    localized:
                        "Basic strategy says \(advice.basicAction.title), but at TC \(trueCount) you \(action.title).",
                    comment: "Casino table feedback, e.g. 'Basic strategy says Hit, but at TC +1 you Stand.'")
            }
            return String(
                localized: "At TC \(trueCount) basic strategy holds: \(action.title).",
                comment: "Casino table feedback, e.g. 'At TC −1 basic strategy holds: Hit.'")
        case .count(let count):
            if kind == .trueCount {
                return String(
                    localized:
                        "Running count \(formattedCount(feedback.runningCount)) ÷ \(formattedDecks(decksRemaining)) decks, rounded down: \(formattedCount(count)).",
                    comment: "Casino table feedback, e.g. 'Running count +7 ÷ 2.5 decks, rounded down: +2.'")
            }
            return String(
                localized: "The running count was \(formattedCount(count)).",
                comment: "Casino table feedback after a running count check, e.g. 'The running count was +4.'")
        }
    }
}
