import SwiftUI

/// A card in a gallery demo.
private struct DemoCard: Identifiable, Hashable {
    let rank: PlayingCardView.Rank
    let suit: PlayingCardView.Suit
    let id = UUID()

    init(_ rank: PlayingCardView.Rank, _ suit: PlayingCardView.Suit) {
        self.rank = rank
        self.suit = suit
    }
}

// MARK: - Playing cards

/// Suits, sizes, the back, turning over, dealing a hand and the running count drill's card change.
struct CardsPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFaceUp = true
    @State private var hand: [DemoCard] = []
    @State private var countIndex = 0

    private static let suits: [DemoCard] = [
        DemoCard(.ace, .spades), DemoCard(.king, .hearts), DemoCard(.ten, .diamonds), DemoCard(.seven, .clubs),
    ]
    private static let hands: [[DemoCard]] = [
        [DemoCard(.ace, .hearts), DemoCard(.six, .diamonds)],
        [DemoCard(.eight, .clubs), DemoCard(.eight, .spades)],
        [DemoCard(.ten, .spades), DemoCard(.six, .hearts)],
    ]
    private static let countCards: [DemoCard] = [
        DemoCard(.five, .spades), DemoCard(.king, .hearts), DemoCard(.two, .diamonds), DemoCard(.nine, .clubs),
        DemoCard(.four, .hearts), DemoCard(.ace, .spades), DemoCard(.six, .diamonds),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                HStack(spacing: 10) {
                    ForEach(Self.suits) { card in
                        PlayingCardView(card.rank, of: card.suit, width: 72)
                    }
                }
                .gallerySection("Suits")

                HStack(alignment: .bottom, spacing: 10) {
                    PlayingCardView(.four, of: .clubs, width: PlayingCardView.Width.review)
                    PlayingCardView(.queen, of: .hearts, width: PlayingCardView.Width.dealer)
                    PlayingCardView(.nine, of: .spades, width: PlayingCardView.Width.player)
                }
                .gallerySection("Review 44, dealer 88, player 100")

                HStack(spacing: 10) {
                    PlayingCardView(.five, of: .clubs, width: PlayingCardView.Width.dealer)
                    PlayingCardView(.jack, of: .diamonds, isFaceUp: false, width: PlayingCardView.Width.dealer)
                }
                .gallerySection("Up card and hole card")

                VStack(spacing: Spacing.m) {
                    PlayingCardView(.ace, of: .diamonds, isFaceUp: isFaceUp, width: PlayingCardView.Width.countDrill)
                    Button {
                        isFaceUp.toggle()
                    } label: {
                        Text(verbatim: isFaceUp ? "Turn face down" : "Turn face up")
                    }
                    .buttonStyle(.secondary)
                }
                .gallerySection("Count drill 156, turning over")

                VStack(spacing: Spacing.m) {
                    HStack(spacing: 10) {
                        ForEach(Array(hand.enumerated()), id: \.element.id) { order, card in
                            PlayingCardView(card.rank, of: card.suit)
                                .dealt(order: order, reduceMotion: reduceMotion)
                        }
                    }
                    .frame(height: PlayingCardView.Width.player * 1.4)
                    Button(action: deal) {
                        Text(verbatim: "Deal a hand")
                    }
                    .buttonStyle(.secondary)
                }
                .gallerySection("Dealing")

                VStack(spacing: Spacing.m) {
                    ZStack {
                        let card = Self.countCards[countIndex % Self.countCards.count]
                        PlayingCardView(card.rank, of: card.suit, width: PlayingCardView.Width.countDrill)
                            .id(countIndex)
                            .transition(.countCard(width: PlayingCardView.Width.countDrill, reduceMotion: reduceMotion))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: PlayingCardView.Width.countDrill * 1.4)
                    Button {
                        withAnimation(Motion.animation(Motion.countCard, reduceMotion: reduceMotion)) {
                            countIndex += 1
                        }
                    } label: {
                        Text(verbatim: "Next card")
                    }
                    .buttonStyle(.secondary)
                }
                .gallerySection("Running count drill")
            }
            .padding(Spacing.m)
        }
        .boardBackground()
        .navigationTitle(Text(verbatim: "Playing cards"))
        .task { deal() }
    }

    /// Clears the table, then deals the next sample hand.
    private func deal() {
        let next = Self.hands.first { $0.map(\.rank) != hand.map(\.rank) } ?? Self.hands[0]
        let hadCards = !hand.isEmpty
        withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) { hand = [] }
        Task {
            if hadCards { try? await Task.sleep(for: .seconds(0.3)) }
            withAnimation(Motion.animation(Motion.deal, reduceMotion: reduceMotion)) {
                hand = next.map { DemoCard($0.rank, $0.suit) }
            }
        }
    }
}

// MARK: - Flashcard board

/// The strategy flashcard layout on the board: top bar, timer, dealer and player zones and the answer pad, with
/// correct and wrong feedback, the correct frame flash and haptics.
struct FlashcardBoardPage: View {
    @State private var isPresented = false

    var body: some View {
        List {
            Section {
                Button {
                    isPresented = true
                } label: {
                    Text(verbatim: "Open the flashcard board")
                }
            } footer: {
                Text(
                    verbatim:
                        "Five sample hands with their basic strategy answers for 6 decks, S17, DAS, late surrender. "
                        + "The real drill gets hands and answers from the engine."
                )
            }
        }
        .navigationTitle(Text(verbatim: "Flashcard board"))
        .fullScreenCover(isPresented: $isPresented) {
            FlashcardBoardDemo()
        }
    }
}

private struct DemoHand {
    let dealer: DemoCard
    let player: [DemoCard]
    let total: String
    let answer: AnswerPad.Answer
}

private struct FlashcardBoardDemo: View {
    private static let hands: [DemoHand] = [
        DemoHand(
            dealer: DemoCard(.three, .clubs), player: [DemoCard(.ace, .hearts), DemoCard(.six, .diamonds)],
            total: "Soft 17", answer: .double),
        DemoHand(
            dealer: DemoCard(.king, .diamonds), player: [DemoCard(.ten, .spades), DemoCard(.six, .hearts)],
            total: "Hard 16", answer: .surrender),
        DemoHand(
            dealer: DemoCard(.six, .spades), player: [DemoCard(.eight, .clubs), DemoCard(.eight, .diamonds)],
            total: "Pair of 8s", answer: .split),
        DemoHand(
            dealer: DemoCard(.four, .hearts), player: [DemoCard(.ten, .diamonds), DemoCard(.two, .clubs)],
            total: "Hard 12", answer: .stand),
        DemoHand(
            dealer: DemoCard(.nine, .clubs), player: [DemoCard(.nine, .hearts), DemoCard(.seven, .spades)],
            total: "Hard 16", answer: .surrender),
    ]
    private static let answerSeconds = 8.0

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var handIndex = 0
    @State private var isDealt = false
    @State private var feedback = AnswerPad.Feedback.none
    @State private var correctCount = 0
    @State private var wrongCount = 0
    @State private var remaining = 1.0
    @State private var isPaused = false

    private var hand: DemoHand { Self.hands[handIndex % Self.hands.count] }

    var body: some View {
        VStack(spacing: 0) {
            BoardTopBar(
                title: Text(verbatim: "Basic Strategy"),
                subtitle: Text(verbatim: "Sample hands, 8 s per answer"),
                isPaused: isPaused,
                onClose: { dismiss() },
                onPauseToggle: { isPaused.toggle() }
            )
            AnswerTimerBar(remaining: remaining)
                .padding(.horizontal, Spacing.m)
                .padding(.top, Spacing.s)
            VStack(spacing: Spacing.s) {
                BoardZoneLabel(Text(verbatim: "Dealer"))
                HStack(spacing: 10) {
                    if isDealt {
                        PlayingCardView(hand.dealer.rank, of: hand.dealer.suit, width: PlayingCardView.Width.dealer)
                            .dealt(order: 0, reduceMotion: reduceMotion)
                        PlayingCardBack(width: PlayingCardView.Width.dealer)
                            .dealt(order: 1, reduceMotion: reduceMotion)
                    }
                }
                .frame(height: PlayingCardView.Width.dealer * 1.4)
            }
            .padding(.top, Spacing.xxl)
            Spacer(minLength: Spacing.xxl)
            VStack(spacing: Spacing.s) {
                HStack(spacing: 10) {
                    if isDealt {
                        ForEach(Array(hand.player.enumerated()), id: \.element.id) { order, card in
                            PlayingCardView(card.rank, of: card.suit)
                                .dealt(order: order + 2, reduceMotion: reduceMotion)
                        }
                    }
                }
                .frame(height: PlayingCardView.Width.player * 1.4)
                Text(verbatim: hand.total)
                    .textRole(.rowTitle)
                    .foregroundStyle(Palette.onBoard)
                BoardZoneLabel(Text(verbatim: "You"))
            }
            .padding(.bottom, Spacing.xxl)
            if case .wrong(_, let correct) = feedback {
                VStack(spacing: Spacing.s) {
                    Text(verbatim: "The right play is \(correct.title)")
                        .textRole(.rowTitle)
                        .foregroundStyle(Palette.textPrimary)
                    Button(action: nextHand) {
                        Text(verbatim: "Continue")
                    }
                    .buttonStyle(.primary)
                }
                .padding(Spacing.m)
                .background(.regularMaterial, in: .rect(cornerRadius: 28, style: .continuous))
                .padding(.horizontal, Spacing.xs)
                .padding(.bottom, Spacing.xs)
                .transition(.feedbackPanel(reduceMotion: reduceMotion))
            }
            AnswerPad(feedback: feedback, onAnswer: answer)
        }
        .boardBackground()
        .correctFlash(trigger: correctCount)
        .haptic(.correctAnswer, trigger: correctCount)
        .haptic(.wrongAnswer, trigger: wrongCount)
        .animation(Motion.animation(Motion.feedbackPanel, reduceMotion: reduceMotion), value: feedback)
        .task { dealIn() }
    }

    private func answer(_ answer: AnswerPad.Answer) {
        if answer == hand.answer {
            feedback = .correct(answer)
            correctCount += 1
            Task {
                try? await Task.sleep(for: .seconds(0.7))
                nextHand()
            }
        } else {
            feedback = .wrong(chosen: answer, correct: hand.answer)
            wrongCount += 1
        }
        withAnimation(.linear(duration: 0.1)) { remaining = 0 }
    }

    private func nextHand() {
        withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) {
            isDealt = false
            feedback = .none
        }
        Task {
            try? await Task.sleep(for: .seconds(0.3))
            handIndex += 1
            dealIn()
        }
    }

    private func dealIn() {
        remaining = 1
        withAnimation(Motion.animation(Motion.deal, reduceMotion: reduceMotion)) {
            isDealt = true
        }
        withAnimation(Motion.timer(seconds: Self.answerSeconds)) {
            remaining = 0
        }
    }
}

extension View {
    /// A card dealt into a hand as the `order`-th card: the deal transition, delayed by the deal stagger.
    fileprivate func dealt(order: Int, reduceMotion: Bool) -> some View {
        transition(.deal(reduceMotion: reduceMotion))
            .transaction { transaction in
                guard transaction.animation != nil, !reduceMotion else { return }
                transaction.animation = Motion.deal.delay(Motion.dealStagger * Double(order))
            }
    }
}

// MARK: - Count check

/// The running count drill stopping for a count check: the keypad in a sheet, a toast when right, the correct
/// count when wrong.
struct CountCheckPage: View {
    /// Hi-Lo: 5 +1, K −1, 2 +1, 9 0, 4 +1, A −1, 6 +1.
    private static let cards: [DemoCard] = [
        DemoCard(.five, .spades), DemoCard(.king, .hearts), DemoCard(.two, .diamonds), DemoCard(.nine, .clubs),
        DemoCard(.four, .hearts), DemoCard(.ace, .spades), DemoCard(.six, .diamonds),
    ]
    private static let runningCount = 2

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var isAsking = false
    @State private var stops = 0
    @State private var toast: ToastMessage?

    var body: some View {
        VStack(spacing: Spacing.xl) {
            Spacer()
            ZStack {
                let card = Self.cards[index]
                PlayingCardView(card.rank, of: card.suit, width: PlayingCardView.Width.countDrill)
                    .id(index)
                    .transition(.countCard(width: PlayingCardView.Width.countDrill, reduceMotion: reduceMotion))
            }
            .frame(height: PlayingCardView.Width.countDrill * 1.4)
            Text(verbatim: "Card \(index + 1) of \(Self.cards.count)")
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
            Spacer()
            Button(action: next) {
                Text(verbatim: index == Self.cards.count - 1 ? "Stop for the count" : "Next card")
            }
            .buttonStyle(.primary)
            .padding(.horizontal, Spacing.m)
            Text(verbatim: "The count is never shown. A check comes at a random moment.")
                .textRole(.footnote)
                .foregroundStyle(Palette.onBoardSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.l)
        }
        .padding(.bottom, Spacing.m)
        .frame(maxWidth: .infinity)
        .boardBackground()
        .toast($toast)
        .haptic(.countCheck, trigger: stops)
        .navigationTitle(Text(verbatim: "Count check"))
        .galleryTextSizeMenu()
        .sheet(isPresented: $isAsking) {
            CountCheckSheet(expected: Self.runningCount) { correct in
                isAsking = false
                if correct {
                    toast = ToastMessage("Correct, \(Self.runningCount.formatted(.signedCount))")
                }
                withAnimation(Motion.animation(Motion.countCard, reduceMotion: reduceMotion)) { index = 0 }
            }
        }
    }

    private func next() {
        if index == Self.cards.count - 1 {
            stops += 1
            isAsking = true
        } else {
            withAnimation(Motion.animation(Motion.countCard, reduceMotion: reduceMotion)) { index += 1 }
        }
    }
}

private struct CountCheckSheet: View {
    let expected: Int
    let onDone: (_ correct: Bool) -> Void

    @State private var entry = CountEntry()
    @State private var given: Int?
    @State private var height: CGFloat = 520

    var body: some View {
        VStack(spacing: Spacing.l) {
            if let given, given != expected {
                wrong(given: given)
            } else {
                Text(verbatim: "What's the running count?")
                    .textRole(.sheetTitle)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.textPrimary)
                CountKeypad(entry: $entry) { value in
                    given = value
                    if value == expected { onDone(true) }
                }
            }
        }
        .padding(.horizontal, Spacing.m)
        .padding(.top, Spacing.xl)
        .padding(.bottom, Spacing.m)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { newHeight in
            height = newHeight
        }
        .presentationDetents([.height(height)])
        .haptic(.wrongAnswer, trigger: given) { _, new in new != nil && new != expected }
        .haptic(.correctCount, trigger: given) { _, new in new == expected }
    }

    private func wrong(given: Int) -> some View {
        VStack(spacing: Spacing.s) {
            Image(systemName: "xmark")
                .font(.headline)
                .foregroundStyle(Palette.error)
                .frame(width: 36, height: 36)
                .background(Palette.errorSoft, in: .circle)
                .accessibilityHidden(true)
            Text(verbatim: "The count was \(expected.formatted(.signedCount))")
                .textRole(.statValue)
                .foregroundStyle(Palette.textPrimary)
            Text(verbatim: "You said \(given.formatted(.signedCount))")
                .textRole(.secondary)
                .foregroundStyle(Palette.textSecondary)
            Button {
                onDone(false)
            } label: {
                Text(verbatim: "Continue")
            }
            .buttonStyle(.primary)
            .padding(.top, Spacing.s)
        }
    }
}

// MARK: - Chart fragment

/// The strategy chart fragment of the feedback panel, with its legend and every action tint.
struct ChartFragmentPage: View {
    @State private var column = 1

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    StrategyChartFragmentView(
                        columns: Self.columns, rows: StrategyChartFragmentView.sample.rows, highlightedRow: 1,
                        highlightedColumn: column)
                    StrategyChartLegend(StrategyChartFragmentView.sample.actions)
                    Stepper(value: $column, in: 0...9) {
                        Text(verbatim: "Dealer card: \(Self.columns[column].title)")
                    }
                }
                .gallerySection("Soft 16 to 18, 6 decks, S17")

                StrategyChartLegend(ActionTag.Action.allCases)
                    .gallerySection("Every chart letter")

                VStack(alignment: .leading, spacing: Spacing.m) {
                    StrategyHeatmapView.sample
                    StrategyHeatmapLegend()
                }
                .gallerySection("Mistake heatmap, hard 12 to 16")
            }
            .padding(Spacing.m)
        }
        .background(Palette.background)
        .navigationTitle(Text(verbatim: "Chart fragment"))
        .galleryTextSizeMenu()
    }

    private static let columns = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "A"].map {
        StrategyChartFragmentView.Column(title: $0, spokenTitle: $0)
    }
}

// MARK: - Controls

/// Buttons, the progress ring, action tags and the toast.
struct ControlsPage: View {
    @State private var progress = 0.6
    @State private var toast: ToastMessage?

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xl) {
                VStack(spacing: Spacing.s) {
                    Button {
                    } label: {
                        Text(verbatim: "Continue")
                    }
                    .buttonStyle(.primary)
                    Button {
                    } label: {
                        Label {
                            Text(verbatim: "Review")
                        } icon: {
                            Image(systemName: "list.bullet")
                        }
                    }
                    .buttonStyle(.secondary)
                    Button {
                    } label: {
                        Text(verbatim: "OK (disabled)")
                    }
                    .buttonStyle(.primary)
                    .disabled(true)
                    Button {
                    } label: {
                        Text(verbatim: "Take the test to skip")
                    }
                    .buttonStyle(.textLink)
                }
                .gallerySection("Primary, secondary, link")

                HStack(spacing: Spacing.s) {
                    GlassIconButton(Text(verbatim: "Close"), systemImage: "xmark") {}
                    GlassIconButton(Text(verbatim: "Pause"), systemImage: "pause.fill") {}
                    Spacer()
                    Button {
                    } label: {
                        Text(verbatim: "Done")
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Palette.textPrimary)
                }
                .gallerySection("Glass: board buttons, toolbar prominent")

                VStack(spacing: Spacing.m) {
                    HStack(spacing: Spacing.l) {
                        ProgressRing(progress: progress) {
                            Text(progress, format: .percent.precision(.fractionLength(0)))
                                .textRole(.rowTitle)
                                .monospacedDigit()
                                .foregroundStyle(Palette.textPrimary)
                        }
                        .frame(width: 96, height: 96)
                        ProgressRing(progress: progress, lineWidth: 5)
                            .frame(width: 34, height: 34)
                    }
                    Slider(value: $progress, in: 0...1) {
                        Text(verbatim: "Progress")
                    }
                }
                .gallerySection("Progress ring")

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    ForEach(ActionTag.Action.allCases, id: \.self) { action in
                        ActionTag.legend(action)
                    }
                    HStack(spacing: Spacing.xs) {
                        Text(verbatim: "You").textRole(.footnote).foregroundStyle(Palette.textSecondary)
                        ActionTag(.stand, label: Text(verbatim: "Stand"))
                        Text(verbatim: "Right").textRole(.footnote).foregroundStyle(Palette.textSecondary)
                        ActionTag(.double, label: Text(verbatim: "Double"))
                    }
                }
                .gallerySection("Action tags")

                HStack(spacing: Spacing.s) {
                    Button {
                        toast = ToastMessage("Correct, +2")
                    } label: {
                        Text(verbatim: "Success")
                    }
                    .buttonStyle(.secondary)
                    Button {
                        toast = ToastMessage("Time is up", kind: .error)
                    } label: {
                        Text(verbatim: "Error")
                    }
                    .buttonStyle(.secondary)
                }
                .gallerySection("Toast")
            }
            .padding(Spacing.m)
        }
        .background(Palette.background)
        .toast($toast)
        .navigationTitle(Text(verbatim: "Controls"))
        .galleryTextSizeMenu()
    }
}

#Preview("Playing cards") {
    NavigationStack { CardsPage() }
}

#Preview("Flashcard board") {
    FlashcardBoardDemo()
}

#Preview("Count check") {
    NavigationStack { CountCheckPage() }
}

#Preview("Chart fragment") {
    NavigationStack { ChartFragmentPage() }
}

#Preview("Controls") {
    NavigationStack { ControlsPage() }
}
