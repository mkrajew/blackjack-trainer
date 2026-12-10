import BlackjackCore
import DesignSystem
import Foundation
import SwiftUI
import TrainingKit

// Maps engine values to DesignSystem components and words (D17): DesignSystem never sees BlackjackCore.

extension PlayingCardView {
    init(_ card: Card, isFaceUp: Bool = true, width: CGFloat = Width.player) {
        self.init(
            PlayingCardView.Rank(rawValue: card.rank.rawValue)!,
            of: PlayingCardView.Suit(card.suit),
            isFaceUp: isFaceUp,
            width: width
        )
    }
}

extension PlayingCardView.Suit {
    init(_ suit: BlackjackCore.Suit) {
        switch suit {
        case .clubs: self = .clubs
        case .diamonds: self = .diamonds
        case .hearts: self = .hearts
        case .spades: self = .spades
        }
    }
}

extension BlackjackCore.Rank {
    /// The rank as printed on a card or a chart header: 2–10, J, Q, K, A.
    var symbol: String { PlayingCardView.Rank(rawValue: rawValue)!.symbol }

    /// The rank as VoiceOver reads it: "Ace", "Ten".
    var spokenName: String { PlayingCardView.Rank(rawValue: rawValue)!.name }
}

extension PlayerAction {
    init(_ answer: AnswerPad.Answer) {
        switch answer {
        case .hit: self = .hit
        case .stand: self = .stand
        case .double: self = .double
        case .split: self = .split
        case .surrender: self = .surrender
        }
    }

    var answer: AnswerPad.Answer {
        switch self {
        case .hit: .hit
        case .stand: .stand
        case .double: .double
        case .split: .split
        case .surrender: .surrender
        }
    }

    var tag: ActionTag.Action {
        switch self {
        case .hit: .hit
        case .stand: .stand
        case .double: .double
        case .split: .split
        case .surrender: .surrender
        }
    }

    /// The play as a word that can start a sentence: "Double".
    var title: String {
        switch self {
        case .hit: String(localized: "Hit", comment: "A blackjack play: take another card")
        case .stand: String(localized: "Stand", comment: "A blackjack play: take no more cards")
        case .double: String(localized: "Double", comment: "A blackjack play: double the bet, take one card")
        case .split: String(localized: "Split", comment: "A blackjack play: split a pair into two hands")
        case .surrender: String(localized: "Surrender", comment: "A blackjack play: give up half the bet")
        }
    }

    /// The play inside a sentence: "double".
    var verb: String {
        switch self {
        case .hit: String(localized: "hit", comment: "A blackjack play inside a sentence, e.g. 'hit against 2'")
        case .stand: String(localized: "stand", comment: "A blackjack play inside a sentence, e.g. 'stand against 2'")
        case .double:
            String(localized: "double", comment: "A blackjack play inside a sentence, e.g. 'double against 3–6'")
        case .split: String(localized: "split", comment: "A blackjack play inside a sentence, e.g. 'split against 2'")
        case .surrender:
            String(localized: "surrender", comment: "A blackjack play inside a sentence, e.g. 'surrender against 10'")
        }
    }
}

extension StrategyChart.Code {
    var tag: ActionTag.Action {
        switch self {
        case .hit: .hit
        case .stand: .stand
        case .doubleOrHit: .double
        case .doubleOrStand: .doubleElseStand
        case .split: .split
        case .splitIfDAS: .splitElseHit
        case .surrenderOrHit: .surrenderElseHit
        case .surrenderOrStand: .surrenderElseStand
        case .surrenderOrSplit: .surrenderElseSplit
        }
    }
}

extension StrategyChart.Row {
    /// A chart row header: "16", "A,6", "8,8".
    var header: String {
        switch self {
        case .hard(let total): total.formatted()
        case .soft(let total): "A,\((total - 11).formatted())"
        case .pair(let rank): "\(rank.symbol),\(rank.symbol)"
        }
    }

    /// The row in words: "Hard 16", "Soft 17", "Pair of 8s".
    var title: String {
        switch self {
        case .hard(let total): String(localized: "Hard \(total)", comment: "A hard hand total, e.g. 'Hard 16'")
        case .soft(let total): String(localized: "Soft \(total)", comment: "A soft hand total, e.g. 'Soft 17'")
        case .pair(let rank):
            switch rank {
            case .ace: String(localized: "Pair of aces", comment: "A pair of aces")
            case .ten: String(localized: "Pair of tens", comment: "A pair of ten-valued cards")
            default:
                String(
                    localized: "Pair of \(rank.symbol)s", comment: "A pair of number cards, e.g. 'Pair of 8s'")
            }
        }
    }
}

extension Hand {
    /// The hand's total in words: "Soft 17", "Hard 16".
    var totalTitle: String {
        isSoft ? StrategyChart.Row.soft(total).title : StrategyChart.Row.hard(total).title
    }
}

extension StrategyChartFragmentView {
    init(_ fragment: StrategyChartFragment) {
        let rows = fragment.rows.map { row in
            StrategyChartFragmentView.Row(
                title: row.row.header, spokenTitle: row.row.title, cells: row.codes.map(\.tag))
        }
        self.init(
            columns: fragment.columns.map {
                StrategyChartFragmentView.Column(title: $0.symbol, spokenTitle: $0.spokenName)
            },
            rows: rows,
            highlightedRow: fragment.rows.firstIndex { $0.row == fragment.highlightedRow } ?? 0,
            highlightedColumn: fragment.columns.firstIndex(of: fragment.highlightedColumn) ?? 0
        )
    }
}

extension StrategyRule {
    /// The rule in one line: "Soft 17: double against 3–6, hit against 2 and 7–A."
    var sentence: String {
        let parts = parts.map { part in
            let runs = part.runs.map { run in
                run.lowerBound == run.upperBound
                    ? run.lowerBound.symbol
                    : String(
                        localized: "\(run.lowerBound.symbol)–\(run.upperBound.symbol)",
                        comment: "A range of dealer cards, e.g. '3–6'")
            }
            return String(
                localized: "\(part.play.verb) against \(runs.formatted(.list(type: .and)))",
                comment: "Part of a strategy rule, e.g. 'double against 3–6' or 'hit against 2 and 7–A'")
        }
        return String(
            localized: "\(row.title): \(parts.formatted(.list(type: .and))).",
            comment: "A strategy rule for a chart row, e.g. 'Soft 17: double against 3–6 and hit against 2 and 7–A.'")
    }
}

/// Formats a count with its sign: "+2", "−1", "0", and "+1.5" for systems with half points.
func formattedCount(_ value: Double) -> String {
    if value == value.rounded() {
        return Int(value).formatted(.signedCount)
    }
    let magnitude = abs(value).formatted(.number.precision(.fractionLength(1)))
    return value < 0 ? "\u{2212}\(magnitude)" : "+\(magnitude)"
}

/// A duration as seconds for a sentence: "1.5", "0.75", "10".
func formattedSeconds(_ duration: Duration) -> String {
    let parts = duration.components
    let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    return seconds.formatted(.number.precision(.fractionLength(0...2)))
}
