import DesignSystem
import SwiftUI
import TrainingKit

/// Where the user starts, picked on the last onboarding screen (docs/LEARNING.md, Settings and first launch).
enum OnboardingLevel {
    /// "I'm new to blackjack": the introduction, from its first guided round.
    case new
    /// "I know how to play": skips the introduction and starts chapter 1 from its first lesson.
    case knowsTheGame
    /// "I know basic strategy": skips the introduction and opens the chapter 1 test-out.
    case knowsBasicStrategy

    /// Whether the answer passes the introduction (D23).
    var skipsIntroduction: Bool { self != .new }

    /// What the answer opens; `nil` if the shipped chapters or lessons cannot be loaded, which leaves the user on
    /// the Learn map.
    var destination: LearnDestination? {
        guard let curriculum = try? Curriculum.builtIn(),
            let basics = curriculum.chapters.first(where: { !$0.isIntroduction })
        else { return nil }
        switch self {
        case .new:
            guard let intro = curriculum.chapters.first(where: \.isIntroduction),
                let scenario = try? IntroLibrary.builtIn().scenarios(inChapter: intro.id).first
            else { return nil }
            return .intro(scenario)
        case .knowsTheGame:
            guard let lesson = try? LessonLibrary.builtIn().lessons(inChapter: basics.id).first else { return nil }
            return .lesson(lesson)
        case .knowsBasicStrategy:
            return .exam(basics)
        }
    }
}

/// The introduction shown on first launch: what the app teaches, then the level question.
///
/// `onFinish` gets the chosen level, or `nil` when the user skips.
struct OnboardingView: View {
    let onFinish: (OnboardingLevel?) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: OnboardingPage

    init(page: OnboardingPage = .game, onFinish: @escaping (OnboardingLevel?) -> Void) {
        _page = State(initialValue: page)
        self.onFinish = onFinish
    }

    var body: some View {
        NavigationStack {
            TabView(selection: $page) {
                ForEach(OnboardingPage.allCases, id: \.self) { page in
                    Group {
                        if page == .level {
                            LevelQuestion(onChoose: onFinish)
                        } else {
                            IntroductionPage(page: page)
                        }
                    }
                    .tag(page)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .safeAreaInset(edge: .bottom) {
                // The level question has its own buttons; hidden rather than removed, so the pages keep their size.
                Button(action: showNextPage) {
                    Text("Next", comment: "Onboarding: shows the next screen")
                }
                .buttonStyle(.primary)
                .padding(Spacing.m)
                .opacity(page == .level ? 0 : 1)
                .disabled(page == .level)
                .accessibilityHidden(page == .level)
            }
            .background(Palette.background)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onFinish(nil)
                    } label: {
                        Text("Skip", comment: "Onboarding: closes the introduction")
                    }
                }
            }
        }
    }

    private func showNextPage() {
        guard let next = OnboardingPage(rawValue: page.rawValue + 1) else { return }
        withAnimation(Motion.animation(Motion.standard, reduceMotion: reduceMotion)) {
            page = next
        }
    }
}

/// The onboarding screens, in order.
enum OnboardingPage: Int, CaseIterable {
    case game
    case strategy
    case counting
    case training
    case level
}

/// One screen about what the app teaches: a picture, a title and a few lines.
private struct IntroductionPage: View {
    let page: OnboardingPage

    var body: some View {
        OnboardingLayout {
            picture
            OnboardingText(title: title, message: message)
        }
    }

    private var title: Text {
        switch page {
        case .game: Text("Learn to play blackjack", comment: "Onboarding title: the game itself")
        case .strategy: Text("Play every hand right", comment: "Onboarding title: basic strategy")
        case .counting: Text("Then count the cards", comment: "Onboarding title: card counting")
        case .training, .level: Text("Learn it step by step", comment: "Onboarding title: how training works")
        }
    }

    private var message: Text {
        switch page {
        case .game:
            Text(
                "Never played? Sit at a table, get your cards and play a few guided rounds. You learn the rules by playing.",
                comment: "Onboarding text: the introduction")
        case .strategy:
            Text(
                "Basic strategy is the best move for every hand against every dealer card: hit, stand, double, split or surrender.",
                comment: "Onboarding text: basic strategy")
        case .counting:
            Text(
                "With the Hi-Lo system you keep a running count of the cards you have seen, so you know when the deck turns in your favor.",
                comment: "Onboarding text: card counting")
        case .training, .level:
            Text(
                "Short lessons, drills that adjust to your pace and an exam at the end of each chapter. For learning only: no real money.",
                comment: "Onboarding text: how training works")
        }
    }

    @ViewBuilder private var picture: some View {
        switch page {
        case .game:
            HStack(spacing: Spacing.xs) {
                PlayingCardView(.king, of: .spades, width: PlayingCardView.Width.player)
                PlayingCardView(.ace, of: .hearts, width: PlayingCardView.Width.player)
            }
        case .strategy:
            HStack(spacing: Spacing.xs) {
                PlayingCardView(.ace, of: .spades, width: PlayingCardView.Width.player)
                PlayingCardView(.seven, of: .hearts, width: PlayingCardView.Width.player)
            }
        case .counting:
            HStack(alignment: .top, spacing: Spacing.s) {
                CountedCard(rank: .five, suit: .diamonds, tag: 1)
                CountedCard(rank: .eight, suit: .clubs, tag: 0)
                CountedCard(rank: .king, suit: .spades, tag: -1)
            }
        case .training, .level:
            Image(systemName: "graduationcap")
                .font(.system(.largeTitle).weight(.semibold))
                .imageScale(.large)
                .foregroundStyle(Palette.accent)
                .padding(Spacing.xl)
                .background(Palette.accentSoft, in: .circle)
                .accessibilityHidden(true)
        }
    }
}

/// A card with its Hi-Lo value under it.
private struct CountedCard: View {
    let rank: PlayingCardView.Rank
    let suit: PlayingCardView.Suit
    let tag: Int

    var body: some View {
        VStack(spacing: Spacing.xs) {
            PlayingCardView(rank, of: suit, width: PlayingCardView.Width.dealer)
            Text(tag, format: .signedCount)
                .textRole(.statValue)
                .foregroundStyle(Palette.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The last screen: where to start.
private struct LevelQuestion: View {
    let onChoose: (OnboardingLevel) -> Void

    var body: some View {
        OnboardingLayout {
            OnboardingText(
                title: Text("Where do you start?", comment: "Onboarding title: the level question"),
                message: Text(
                    "New to blackjack? Start with guided rounds at a table. Already know the game, or basic strategy? Skip ahead.",
                    comment: "Onboarding text under the level question"))
            VStack(spacing: Spacing.s) {
                Button {
                    onChoose(.new)
                } label: {
                    Text("I'm new to blackjack", comment: "Onboarding answer: starts the introduction")
                }
                .buttonStyle(.primary)
                Button {
                    onChoose(.knowsTheGame)
                } label: {
                    Text("I know how to play", comment: "Onboarding answer: skips the introduction, starts chapter 1")
                }
                .buttonStyle(.secondary)
                Button {
                    onChoose(.knowsBasicStrategy)
                } label: {
                    Text("I know basic strategy", comment: "Onboarding answer: opens the chapter 1 test-out")
                }
                .buttonStyle(.secondary)
            }
        }
    }
}

/// A centered column that scrolls when large text does not fit.
private struct OnboardingLayout<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: Spacing.xxl) {
                    content
                }
                .padding(.horizontal, Spacing.xl)
                // Room for the page dots.
                .padding(.vertical, Spacing.xxl * 2)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

/// A screen's title and the lines under it.
private struct OnboardingText: View {
    let title: Text
    let message: Text

    var body: some View {
        VStack(spacing: Spacing.s) {
            title
                .textRole(.summaryTitle)
                .foregroundStyle(Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            message
                .textRole(.body)
                .foregroundStyle(Palette.textSecondary)
        }
        .multilineTextAlignment(.center)
    }
}

#Preview("The game") {
    OnboardingView(onFinish: { _ in })
}

#Preview("Basic strategy") {
    OnboardingView(page: .strategy, onFinish: { _ in })
}

#Preview("Counting, dark") {
    OnboardingView(page: .counting, onFinish: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Training") {
    OnboardingView(page: .training, onFinish: { _ in })
}

#Preview("Level question") {
    OnboardingView(page: .level, onFinish: { _ in })
}

#Preview("Level question, large text") {
    OnboardingView(page: .level, onFinish: { _ in })
        .dynamicTypeSize(.accessibility3)
}
