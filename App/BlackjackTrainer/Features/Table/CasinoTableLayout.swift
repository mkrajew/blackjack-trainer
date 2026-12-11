import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// The casino table as a player sees it (D22): the dealer at the top, the other players around an oval arc below
/// the dealer, as at a real table, and the user's spot at the bottom centre with its hands (side by side after a
/// split), the bet and, once settled, the results.
///
/// It draws a ``TableSnapshot`` exactly as the engine made it; it never works out cards or results (D4). The
/// chapter 2 table view uses it without a user spot.
struct CasinoTableLayout: View {
    let snapshot: TableSnapshot
    /// Hand totals of the user's hands (a hint at the first levels).
    var showsTotals = false
    /// The small discard tray in the corner, to judge decks remaining.
    var showsTray = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Spacing.xs) {
            arc
            if let seat = snapshot.userSeat {
                UserSpotView(seat: seat, showsTotals: showsTotals, isSettled: snapshot.isSettled)
            }
        }
        .padding(.horizontal, Spacing.s)
        .padding(.top, Spacing.m)
        .padding(.bottom, Spacing.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if showsTray {
                MiniTrayView(tray: snapshot.tray)
                    .padding(Spacing.s)
            }
        }
        .animation(Motion.animation(Motion.deal, reduceMotion: reduceMotion), value: snapshot)
    }

    // MARK: Dealer

    private var dealer: some View {
        VStack(spacing: Spacing.xs) {
            BoardZoneLabel(Text("Dealer", comment: "Board zone label above the dealer's cards"))
            HStack(spacing: -Self.dealerWidth * 0.45) {
                ForEach(Array(snapshot.dealer.enumerated()), id: \.offset) { _, card in
                    PlayingCardView(card, width: Self.dealerWidth)
                        .transition(.deal(reduceMotion: reduceMotion))
                }
                if snapshot.showsHoleCard {
                    PlayingCardBack(width: Self.dealerWidth)
                        .transition(.deal(reduceMotion: reduceMotion))
                }
            }
            .frame(height: Self.dealerWidth * 1.4)
            Text(dealerTotal ?? " ")
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
                .accessibilityHidden(dealerTotal == nil)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dealerLabel)
    }

    /// The dealer's total once more than the up card is face up.
    private var dealerTotal: String? {
        guard snapshot.dealer.count >= 2 else { return nil }
        return snapshot.dealerHand.outcomeTitle
    }

    private var dealerLabel: Text {
        let cards = spokenCards(snapshot.dealer)
        if snapshot.showsHoleCard {
            return Text(
                "Dealer: \(cards), hole card face down",
                comment: "VoiceOver: the dealer's cards, e.g. 'Dealer: Ten, hole card face down'")
        }
        if snapshot.dealer.isEmpty {
            return Text("Dealer: no cards yet", comment: "VoiceOver: the dealer before the deal")
        }
        return Text(
            "Dealer: \(cards), \(dealerTotal ?? "")",
            comment: "VoiceOver: the dealer's cards and total, e.g. 'Dealer: Ten, Seven, 17'")
    }

    // MARK: Other players

    /// The dealer at the top centre and the other players on the lower half of an oval around the table. The user's
    /// place on the arc (the middle, where the user's spot sits below) is left free, so the others keep their order
    /// left to right on either side of the user.
    private var arc: some View {
        GeometryReader { proxy in
            let others = snapshot.seats.enumerated().filter { !$0.element.isUser }
            let userSlot = snapshot.seats.firstIndex(where: \.isUser)
            let width = otherCardWidth(seats: others.count)
            let seatSize = CGSize(width: width * 2.4, height: width * 2.3)
            let points = Self.arcPoints(
                count: others.count, gap: userSlot, in: proxy.size, seat: seatSize,
                top: Self.dealerWidth * 0.9)
            ZStack {
                dealer
                    .position(x: proxy.size.width / 2, y: Self.dealerWidth * 0.9)
                ForEach(Array(others.enumerated()), id: \.offset) { index, other in
                    OtherSeatView(
                        seat: other.element, number: index + 1, cardWidth: width, isSettled: snapshot.isSettled
                    )
                    .frame(width: seatSize.width, height: seatSize.height, alignment: .top)
                    .position(points[index])
                }
            }
        }
        .frame(minHeight: 260)
    }

    /// Centres of `count` seats on the lower half of an oval: from the left end, down through the bottom, up to the
    /// right end, evenly spaced. With `gap`, that slot (the user's) stays free.
    static func arcPoints(count: Int, gap: Int?, in size: CGSize, seat: CGSize, top: CGFloat) -> [CGPoint] {
        let slots = count + (gap == nil ? 0 : 1)
        guard slots > 0 else { return [] }
        let start = 0.15 * Double.pi
        let radiusX = max(size.width / 2 - seat.width / 2, 0)
        let radiusY = max(size.height - seat.height / 2 - top, 0)
        return (0..<slots).filter { $0 != gap }.map { slot in
            let angle =
                slots == 1 ? Double.pi / 2 : start + (Double.pi - 2 * start) * Double(slot) / Double(slots - 1)
            return CGPoint(
                x: size.width / 2 - radiusX * CGFloat(cos(angle)),
                y: top + radiusY * CGFloat(sin(angle)))
        }
    }

    /// Smaller cards for a fuller table; larger ones for the chapter 2 table view, where there is no user spot.
    private func otherCardWidth(seats: Int) -> CGFloat {
        if snapshot.userSeat == nil { return 52 }
        return seats <= 2 ? 46 : 38
    }

    static let dealerWidth: CGFloat = 62
}

/// A virtual player's spot: the hands as small overlapping cards and, once settled, the result.
private struct OtherSeatView: View {
    let seat: TableSnapshot.Seat
    let number: Int
    let cardWidth: CGFloat
    let isSettled: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            ForEach(Array(seat.hands.enumerated()), id: \.offset) { _, hand in
                // A cascade down and to the right, so a long hand grows in both directions instead of only sideways.
                ZStack(alignment: .topLeading) {
                    ForEach(Array(hand.hand.cards.enumerated()), id: \.offset) { index, card in
                        PlayingCardView(card, width: cardWidth)
                            .offset(x: cardWidth * 0.3 * CGFloat(index), y: cardWidth * 0.2 * CGFloat(index))
                            .transition(.deal(reduceMotion: reduceMotion))
                    }
                }
                .frame(
                    width: cardWidth * (1 + 0.3 * CGFloat(max(hand.hand.cards.count - 1, 0))),
                    height: cardWidth * (1.4 + 0.2 * CGFloat(max(hand.hand.cards.count - 1, 0))),
                    alignment: .topLeading
                )
                .padding(3)
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.s, style: .continuous)
                        .strokeBorder(Palette.onBoard.opacity(hand.isActive ? 0.9 : 0), lineWidth: 2)
                }
            }
            if seat.hands.isEmpty {
                RoundedRectangle(cornerRadius: Radius.s, style: .continuous)
                    .strokeBorder(Palette.onBoardSecondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4]))
                    .frame(width: cardWidth, height: cardWidth * 1.4)
            }
            if isSettled, let net = seat.net {
                Text(formattedNet(net))
                    .textRole(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Palette.onBoardSecondary)
            }
        }
        .frame(minHeight: cardWidth * 1.4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(
                "Player \(number): \(seat.hands.map { spokenCards($0.hand.cards) }.formatted(.list(type: .and)))",
                comment: "VoiceOver: a virtual player's cards, e.g. 'Player 2: Ten, Six'"))
    }
}

/// The user's spot: the hands side by side, the active one ringed, the bet and the results.
private struct UserSpotView: View {
    let seat: TableSnapshot.Seat
    let showsTotals: Bool
    let isSettled: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Smaller cards after a split, so up to four hands fit side by side.
    private var cardWidth: CGFloat {
        switch seat.hands.count {
        case ...1: 66
        case 2: 56
        case 3: 44
        default: 36
        }
    }

    var body: some View {
        VStack(spacing: Spacing.xs) {
            HStack(alignment: .top, spacing: Spacing.s) {
                ForEach(Array(seat.hands.enumerated()), id: \.offset) { _, hand in
                    handView(hand)
                }
            }
            .frame(minHeight: 66 * 1.4 + 8)
            HStack(spacing: Spacing.xs) {
                BoardZoneLabel(Text("You", comment: "Board zone label under the player's cards"))
                if seat.bet > 0 {
                    Text(unitsText(seat.bet))
                        .textRole(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Palette.onBoard)
                        .padding(.horizontal, Spacing.xs)
                        .padding(.vertical, 2)
                        .background(Palette.onBoard.opacity(0.15), in: .capsule)
                        .accessibilityLabel(
                            Text("Your bet: \(unitsText(seat.bet))", comment: "VoiceOver: the bet so far"))
                }
                if seat.tookInsurance {
                    Text("Insured", comment: "Table: the user took insurance")
                        .textRole(.footnote)
                        .foregroundStyle(Palette.onBoardSecondary)
                }
            }
        }
    }

    private func handView(_ hand: TableSnapshot.SeatHand) -> some View {
        VStack(spacing: Spacing.xxs) {
            HStack(spacing: -cardWidth * (hand.hand.cards.count > 4 ? 0.7 : 0.55)) {
                ForEach(Array(hand.hand.cards.enumerated()), id: \.offset) { _, card in
                    PlayingCardView(card, width: cardWidth)
                        .transition(.deal(reduceMotion: reduceMotion))
                }
            }
            .padding(4)
            .overlay {
                RoundedRectangle(cornerRadius: Radius.m, style: .continuous)
                    .strokeBorder(
                        Palette.onBoard.opacity(hand.isActive && seat.hands.count > 1 ? 0.9 : 0), lineWidth: 2)
            }
            if isSettled, let net = hand.net, let outcome = hand.outcome {
                Text(outcome.title(net: net))
                    .textRole(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(net > 0 ? Palette.onBoard : Palette.onBoardSecondary)
            } else if showsTotals && !hand.hand.cards.isEmpty {
                Text(hand.hand.outcomeTitle)
                    .textRole(.footnote)
                    .foregroundStyle(Palette.onBoard)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(handLabel(hand))
    }

    private func handLabel(_ hand: TableSnapshot.SeatHand) -> Text {
        let cards = spokenCards(hand.hand.cards)
        if isSettled, let net = hand.net, let outcome = hand.outcome {
            return Text(
                "Your hand: \(cards), \(outcome.title(net: net))",
                comment: "VoiceOver: the user's hand and its result, e.g. 'Your hand: Ten, Nine, Win +1'")
        }
        if showsTotals {
            return Text(
                "Your hand: \(cards), \(hand.hand.outcomeTitle)",
                comment: "VoiceOver: the user's hand and total, e.g. 'Your hand: Ten, Six, Hard 16'")
        }
        return Text("Your hand: \(cards)", comment: "VoiceOver: the user's hand, e.g. 'Your hand: Ten, Six'")
    }
}

/// A small shoe and discard tray in the corner of the table.
struct MiniTrayView: View {
    let tray: TrayState

    var body: some View {
        VStack(spacing: 2) {
            CardEdgeStack(fraction: Double(tray.cardsDealt) / Double(max(tray.totalCards, 1)), marks: 0)
                .frame(width: 30, height: 52)
            Text("Tray", comment: "Label under the small discard tray on the casino table")
                .font(.caption2)
                .foregroundStyle(Palette.onBoardSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(
                "Discard tray: \(Double(tray.cardsDealt) / Double(max(tray.totalCards, 1)), format: .percent.precision(.fractionLength(0))) of a \(tray.decks)-deck shoe",
                comment: "VoiceOver label of the shoe and discard tray, e.g. 'Discard tray: 42 % of a 6-deck shoe'"))
    }
}

// MARK: - Words

/// The ranks as VoiceOver reads them: "Ten, Six".
func spokenCards(_ cards: [Card]) -> String {
    cards.map(\.rank.spokenName).formatted(.list(type: .and))
}

/// Units won or lost with the sign: "+2", "−1", "+1.5", "0".
func formattedNet(_ net: Double) -> String {
    formattedCount(net)
}

extension Hand {
    /// The total as the table shows it: "Blackjack", "Bust", "Soft 17", "Hard 16".
    var outcomeTitle: String {
        if isBlackjack { return String(localized: "Blackjack", comment: "A hand of an ace and a ten-valued card") }
        if isBusted { return String(localized: "Bust", comment: "A hand over 21") }
        return totalTitle
    }
}

extension Round.Outcome {
    /// The result of a settled hand with the units: "Win +2", "Push", "Bust −1".
    func title(net: Double) -> String {
        let units = formattedNet(net)
        return switch self {
        case .blackjack:
            String(localized: "Blackjack \(units)", comment: "Table result of a hand, e.g. 'Blackjack +1.5'")
        case .win: String(localized: "Win \(units)", comment: "Table result of a hand, e.g. 'Win +2'")
        case .push: String(localized: "Push", comment: "Table result: the hand ties the dealer")
        case .loss: String(localized: "Loss \(units)", comment: "Table result of a hand, e.g. 'Loss −1'")
        case .bust: String(localized: "Bust \(units)", comment: "Table result of a hand, e.g. 'Bust −1'")
        case .surrender:
            String(localized: "Surrender \(units)", comment: "Table result of a hand, e.g. 'Surrender −0.5'")
        }
    }
}

// MARK: - Previews

extension TableSnapshot {
    /// A table in the middle of a round, dealt by the engine, for previews: the user to act at a table of `players`.
    static func preview(players: Int = 3, seed: UInt64 = 12) -> TableSnapshot {
        let advisor = try! StrategyAdvisor(rules: .standard, countingSystem: nil)
        var game = TableGame(rules: .standard, system: .hiLo, advisor: advisor, generator: SeededGenerator(seed: seed))
        game.burn(120)
        for _ in 0..<20 {
            game.startRound(spots: players + 1, userSpot: CasinoTableDrill.userSpot(players: players), userBet: 2)
            while true {
                switch game.step() {
                case .frame: continue
                case .userInsurance: game.resolveInsurance(userTakes: false)
                case .userPlay: return game.snapshot
                case .roundOver: break
                }
                if game.round == nil { break }
            }
        }
        return game.snapshot
    }

    /// The same table once settled, for previews.
    static func settledPreview(players: Int = 3, seed: UInt64 = 12) -> TableSnapshot {
        let advisor = try! StrategyAdvisor(rules: .standard, countingSystem: nil)
        var game = TableGame(rules: .standard, system: .hiLo, advisor: advisor, generator: SeededGenerator(seed: seed))
        game.burn(120)
        var last = game.snapshot
        game.startRound(spots: players + 1, userSpot: CasinoTableDrill.userSpot(players: players), userBet: 2)
        while true {
            switch game.step() {
            case .frame(let frame): last = frame.snapshot
            case .userInsurance: game.resolveInsurance(userTakes: false)
            case .userPlay(let turn):
                game.perform(advisor.action(for: turn.hand, dealerUpCard: turn.dealerUpCard.rank), fallback: .stand)
            case .roundOver: return last
            }
        }
    }
}

#Preview("Table, user to act") {
    CasinoTableLayout(snapshot: .preview(), showsTotals: true)
        .boardBackground()
}

#Preview("Table, settled, full, dark") {
    CasinoTableLayout(snapshot: .settledPreview(players: 5))
        .boardBackground()
        .preferredColorScheme(.dark)
}
