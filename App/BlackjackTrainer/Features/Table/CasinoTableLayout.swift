import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// The casino table as a player sees it (D22): the dealer at the top centre, the other players in two columns at the
/// sides and the user's spot at the bottom centre with its hands (side by side after a split), the bet and, once
/// settled, the results.
///
/// It draws a ``TableSnapshot`` exactly as the engine made it; it never works out cards or results (D4). The
/// chapter 2 table view uses it without a user spot.
struct CasinoTableLayout: View {
    let snapshot: TableSnapshot
    /// Hand totals of the user's hands (a hint at the first levels).
    var showsTotals = false
    /// The small discard tray under the dealer, to judge decks remaining.
    var showsTray = true
    /// The user's bet and win as stacks of chips (the introduction).
    var showsChips = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Spacing.xs) {
            arc
            if let seat = snapshot.userSeat {
                UserSpotView(
                    seat: seat, showsTotals: showsTotals, showsChips: showsChips, isSettled: snapshot.isSettled)
            }
        }
        .padding(.horizontal, Spacing.s)
        .padding(.top, Spacing.m)
        .padding(.bottom, Spacing.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(Motion.animation(Motion.deal, reduceMotion: reduceMotion), value: snapshot)
    }

    // MARK: Dealer

    private var dealer: some View {
        VStack(spacing: Spacing.xs) {
            BoardZoneLabel(Text("Dealer", comment: "Board zone label above the dealer's cards"))
            HStack(spacing: -Self.dealerWidth * 0.55) {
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

    /// The dealer at the top centre and the other players in two columns at the sides, each seat in its own row,
    /// spread evenly from top to bottom. The players before the user in the dealing order sit on the left, those
    /// after on the right; the user's spot spans the width below.
    private var arc: some View {
        let others = snapshot.seats.enumerated().filter { !$0.element.isUser }
        let split = snapshot.seats.firstIndex(where: \.isUser) ?? (others.count + 1) / 2
        let left = others.filter { $0.offset < split }
        let right = others.filter { $0.offset >= split }
        let width = otherCardWidth
        return HStack(alignment: .top, spacing: Spacing.xs) {
            column(left, cardWidth: width)
            VStack(spacing: Spacing.m) {
                dealer
                if showsTray {
                    MiniTrayView(tray: snapshot.tray)
                }
            }
            .frame(maxWidth: .infinity)
            column(right, cardWidth: width)
        }
        .frame(maxHeight: .infinity)
    }

    /// One side of the table: the seats evenly spread over the height, each with its number in the dealing order.
    private func column(_ seats: [EnumeratedSequence<[TableSnapshot.Seat]>.Element], cardWidth: CGFloat) -> some View {
        VStack(spacing: Spacing.xs) {
            ForEach(seats, id: \.offset) { seat in
                OtherSeatView(
                    seat: seat.element, number: seat.offset + 1 - (seat.offset > userIndex ? 1 : 0),
                    cardWidth: cardWidth, isSettled: snapshot.isSettled
                )
                .frame(maxHeight: .infinity)
            }
        }
        .frame(width: cardWidth * 2.4)
        .frame(maxHeight: .infinity)
    }

    /// The user's index in the dealing order, or past the end without a user spot.
    private var userIndex: Int { snapshot.seats.firstIndex(where: \.isUser) ?? snapshot.seats.count }

    /// Smaller cards for a fuller table; larger ones for the chapter 2 table view, where there is no user spot.
    private var otherCardWidth: CGFloat {
        snapshot.userSeat == nil ? 46 : 40
    }

    static let dealerWidth: CGFloat = 54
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
                            .offset(x: cardWidth * 0.28 * CGFloat(index), y: cardWidth * 0.2 * CGFloat(index))
                            .transition(.deal(reduceMotion: reduceMotion))
                    }
                }
                .frame(
                    width: cardWidth * (1 + 0.28 * CGFloat(max(hand.hand.cards.count - 1, 0))),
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
    let showsChips: Bool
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
            if showsChips && seat.insuranceBet > 0 {
                insurance
            }
            HStack(spacing: Spacing.xs) {
                BoardZoneLabel(Text("You", comment: "Board zone label under the player's cards"))
                if seat.bet > 0 && !showsChips {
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
                if showsChips, isSettled, let net = seat.net {
                    RoundTotal(net: net + (seat.insuranceNet ?? 0), delay: seat.insuranceBet > 0 ? 5200 : 2000)
                }
                if seat.tookInsurance && !showsChips {
                    Text("Insured", comment: "Table: the user took insurance")
                        .textRole(.footnote)
                        .foregroundStyle(Palette.onBoardSecondary)
                }
            }
        }
    }

    /// The insurance bet: half the bet, put down next to the hands; paid 2 to 1 if the dealer has a blackjack, taken
    /// by the dealer if not.
    private var insurance: some View {
        HStack(spacing: Spacing.s) {
            Text("Insurance", comment: "Table: label beside the chips of the insurance bet")
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
            HandBetChips(
                bet: Int(seat.insuranceBet.rounded(.up)), isDoubled: false,
                net: isSettled ? seat.insuranceNet : nil, pace: 1.8, sweepDelay: 900)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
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
            if showsChips && seat.bet > 0 {
                // With insurance on the table it is settled first, then the dealer takes the hand's chips.
                HandBetChips(
                    bet: seat.bet, isDoubled: hand.hand.isDoubled || hand.isDoubleBetPlaced,
                    net: isSettled ? hand.net : nil, sweepDelay: seat.insuranceBet > 0 ? 3000 : 900)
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

/// What the whole round came to, once the chips have moved: up, down or even.
private struct RoundTotal: View {
    let net: Double
    /// Milliseconds after the table settles; the chips move first.
    let delay: Int

    @State private var shown = false

    var body: some View {
        Label {
            if net > 0 {
                Text(
                    "Round: \(formattedNet(net)), you are up",
                    comment: "Table: the round's result, e.g. 'Round: +2, you are up'")
            } else if net < 0 {
                Text(
                    "Round: \(formattedNet(net)), you are down",
                    comment: "Table: the round's result, e.g. 'Round: −3, you are down'")
            } else {
                Text("Round: 0, you break even", comment: "Table: the round's result when nothing was won or lost")
            }
        } icon: {
            Image(systemName: net > 0 ? "arrow.up.right" : net < 0 ? "arrow.down.right" : "equal")
        }
        .textRole(.footnote)
        .fontWeight(.semibold)
        .foregroundStyle(Palette.onBoard)
        .padding(.horizontal, Spacing.s)
        .padding(.vertical, Spacing.xxs)
        .background(Palette.onBoard.opacity(0.15), in: .capsule)
        .opacity(shown ? 1 : 0)
        .scaleEffect(shown ? 1 : 0.85)
        .task {
            try? await Task.sleep(for: .milliseconds(delay))
            withAnimation(Motion.standard) { shown = true }
        }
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
