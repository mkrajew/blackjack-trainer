import BlackjackCore
import DesignSystem
import SwiftUI
import TrainingKit

/// One guided scenario of the introduction, played at the casino table: the coach's note over the table, the answer
/// pad for the user's moves and a Deal button. Cards, totals, payouts and the other players' moves all come from
/// the engine (`IntroGame`); this only shows them and passes the user's choices back.
///
/// Reaching the end of the scenario's last round marks it as played, and the introduction is passed once every
/// scenario is.
struct IntroRoundView: View {
    let scenario: IntroScenario
    /// The guided round that follows, if any: after this one the user goes straight on to it.
    let next: IntroScenario?
    let onNext: () -> Void

    @Environment(TrainingStore.self) private var training
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var game: IntroGame?
    @State private var table: TableSnapshot?
    @State private var step = Step.ready
    @State private var running: Task<Void, Never>?
    @State private var completions = 0

    /// What the user can do right now.
    private enum Step: Equatable {
        /// An empty table: Deal.
        case ready
        /// Cards are coming; nothing to do.
        case dealing
        case acting(offered: Set<PlayerAction>)
        case insurance
        /// The round is settled: Next round, or Done after the last.
        case over
    }

    init(scenario: IntroScenario, next: IntroScenario? = nil, onNext: @escaping () -> Void = {}) {
        self.scenario = scenario
        self.next = next
        self.onNext = onNext
        _game = State(initialValue: try? IntroGame(scenario: scenario, seed: .random(in: .min ... .max)))
    }

    var body: some View {
        VStack(spacing: 0) {
            BoardTopBar(
                title: Text(scenario.localizedTitle),
                subtitle: subtitle,
                onClose: { dismiss() }
            )
            if let table = table ?? game?.emptyTable {
                CasinoTableLayout(snapshot: table, showsTotals: true, showsTray: false, showsChips: true)
            } else {
                Spacer()
            }
            bottom
        }
        .boardBackground()
        .haptic(.milestoneCompleted, trigger: completions)
        .onDisappear { running?.cancel() }
    }

    private var subtitle: Text? {
        guard let game, game.rounds > 1 else { return nil }
        guard game.round > 1 || step == .over else {
            return Text(
                "Round \(game.round) of \(game.rounds)",
                comment: "Introduction board subtitle: the round of the guided scenario, e.g. 'Round 2 of 3'")
        }
        return Text(
            "Round \(game.round) of \(game.rounds) · total \(formattedNet(game.balance))",
            comment:
                "Introduction board subtitle: the round and the units won or lost so far, e.g. 'Round 2 of 3 · total +1'"
        )
    }

    // MARK: Bottom

    @ViewBuilder private var bottom: some View {
        VStack(spacing: Spacing.xs) {
            if let note = game?.note, step != .insurance {
                CoachNote(key: note)
            }
            switch step {
            case .ready:
                bigButton(Text("Deal", comment: "Introduction: deals the cards"), action: deal)
            case .dealing:
                Color.clear.frame(height: 0)
            case .acting(let offered):
                AnswerPad(unavailable: Set(PlayerAction.allCases.filter { !offered.contains($0) }.map(\.answer))) {
                    play(PlayerAction($0))
                }
            case .insurance:
                if let note = game?.note {
                    CoachNote(key: note)
                } else {
                    CoachNote(text: insuranceText)
                }
                InsurancePad { takes in
                    game?.resolveInsurance(takes: takes)
                    step = .dealing
                    // The insurance chips stay a while on the table before the dealer turns anything over.
                    pump(lingerOnFirstFrame: 1800)
                }
            case .over:
                if game?.note == nil {
                    CoachNote(text: overText)
                }
                if game?.isLastRound == false {
                    bigButton(Text("Next round", comment: "Introduction: deals the next round"), action: nextRound)
                } else if let next {
                    bigButton(
                        Text("Next: \(next.localizedTitle)", comment: "Introduction: goes on to the next guided round"),
                        action: onNext)
                } else {
                    bigButton(Text("Done", comment: "Introduction: ends the guided round"), action: { dismiss() })
                }
            }
        }
        .padding(.bottom, Spacing.xs)
        .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: game?.note)
        .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: step)
    }

    private func bigButton(_ title: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) { title }
            .buttonStyle(.primary)
            .padding(.horizontal, Spacing.m)
            .padding(.bottom, Spacing.xs)
    }

    private var insuranceText: LocalizedStringKey {
        "The dealer shows an ace. Insurance is a side bet of half your bet that the dealer has a blackjack. It pays 2 to 1, which cancels the loss of your hand; if there is no blackjack you lose the insurance chips. That happens more often than not, so say No for now."
    }

    private var overText: LocalizedStringKey {
        "That is the round. Cards go away and the dealer deals again."
    }

    // MARK: Flow

    private func deal() {
        game?.deal()
        step = .dealing
        pump()
    }

    private func play(_ action: PlayerAction) {
        game?.play(action)
        step = .dealing
        pump()
    }

    private func nextRound() {
        guard game?.nextRound() == true else { return }
        table = game?.emptyTable
        step = .ready
    }

    /// Shows the table card by card until the user must act or the round is over.
    private func pump(lingerOnFirstFrame: Int = 0) {
        running?.cancel()
        running = Task {
            var linger = lingerOnFirstFrame
            while !Task.isCancelled, let event = game?.next() {
                switch event {
                case .frame(let snapshot):
                    withAnimation(Motion.animation(Motion.deal, reduceMotion: reduceMotion)) { table = snapshot }
                    try? await Task.sleep(for: .milliseconds((reduceMotion ? 150 : 520) + linger))
                    linger = 0
                case .play(_, let offered):
                    step = .acting(offered: offered)
                    return
                case .insurance:
                    step = .insurance
                    return
                case .roundOver(let snapshot):
                    withAnimation(Motion.animation(Motion.deal, reduceMotion: reduceMotion)) { table = snapshot }
                    step = .over
                    if game?.isLastRound == true, let game {
                        // If saving fails the round only stays unmarked; there is nothing the user could do here.
                        try? training.markScenarioPlayed(game.scenario)
                        completions += 1
                    }
                    return
                }
            }
        }
    }
}

/// The coach's words in a panel over the table.
private struct CoachNote: View {
    let text: LocalizedStringKey

    init(key: String) {
        text = LocalizedStringKey(key)
    }

    init(text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        FeedbackPanel {
            Label {
                Text(text)
                    .textRole(.callout)
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "lightbulb")
                    .foregroundStyle(Palette.accent)
                    .accessibilityHidden(true)
            }
        }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

extension IntroScenario {
    /// The title from the String Catalog (the JSON holds the key).
    var localizedTitle: String {
        String(localized: String.LocalizationValue(title))
    }
}

/// The guided rounds of a chapter one after the other: finishing a round opens the next without a trip to the Learn
/// map. The last one ends with Done.
struct IntroFlowView: View {
    @State private var scenario: IntroScenario
    private let rounds: [IntroScenario]

    init(start: IntroScenario) {
        _scenario = State(initialValue: start)
        rounds = (try? IntroLibrary.builtIn().scenarios(inChapter: start.chapter)) ?? [start]
    }

    private var next: IntroScenario? {
        guard let index = rounds.firstIndex(where: { $0.id == scenario.id }), rounds.indices.contains(index + 1)
        else { return nil }
        return rounds[index + 1]
    }

    var body: some View {
        IntroRoundView(scenario: scenario, next: next) {
            if let next { withAnimation(Motion.standard) { scenario = next } }
        }
        .id(scenario.id)
        .transition(.opacity)
    }
}

#Preview("First hand") {
    IntroRoundView(scenario: IntroRoundView.sample("first-hand"))
        .previewEnvironment()
}

#Preview("Soft hand, dark") {
    IntroRoundView(scenario: IntroRoundView.sample("soft-hand"))
        .previewEnvironment()
        .preferredColorScheme(.dark)
}

#Preview("Other players") {
    IntroRoundView(scenario: IntroRoundView.sample("table"))
        .previewEnvironment()
}

#Preview("Free rounds, large text") {
    IntroRoundView(scenario: IntroRoundView.sample("free-play"))
        .previewEnvironment()
        .dynamicTypeSize(.accessibility2)
}

extension IntroRoundView {
    /// A shipped scenario, for previews.
    static func sample(_ id: String) -> IntroScenario {
        try! IntroLibrary.builtIn().scenario(id)!
    }
}
