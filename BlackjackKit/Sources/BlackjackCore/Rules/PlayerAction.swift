/// A decision the player makes on a hand.
public enum PlayerAction: String, Codable, CaseIterable, Hashable, Sendable {
    case hit, stand, double, split, surrender
}

extension RuleSet {
    /// What these rules let the player do with `hand` when the spot holds `handsOnSpot` hands (more than one after
    /// a split). A busted, doubled or surrendered hand allows nothing.
    public func allowedActions(for hand: Hand, handsOnSpot: Int = 1) -> Set<PlayerAction> {
        guard !hand.isBusted && !hand.isDoubled && !hand.isSurrendered else { return [] }
        let canSplit =
            hand.isPair && handsOnSpot < maxHands && (hand.pairRank != .ace || !hand.isFromSplit || resplitAces)
        if hand.isSplitAces && !hitSplitAces {
            return canSplit ? [.stand, .split] : [.stand]
        }
        var actions: Set<PlayerAction> = [.stand]
        if hand.total < 21 { actions.insert(.hit) }
        if allowsDouble(on: hand) { actions.insert(.double) }
        if canSplit { actions.insert(.split) }
        if surrender == .late && handsOnSpot == 1 && hand.cards.count == 2 && !hand.isFromSplit {
            actions.insert(.surrender)
        }
        return actions
    }
}
