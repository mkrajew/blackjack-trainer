import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Introduction")
struct IntroTests {
    private let library: IntroLibrary

    init() throws {
        library = try IntroLibrary.builtIn()
    }

    /// Plays a scenario's first round with the actions in order, as a player would, and returns what the user's
    /// first hand ended as, with the notes the coach showed on the way.
    private func play(
        _ id: String, _ actions: [PlayerAction]
    ) throws -> (outcome: Round.Outcome?, net: Double?, notes: [String], snapshot: TableSnapshot) {
        let scenario = try #require(library.scenario(id))
        var game = try IntroGame(scenario: scenario, seed: 7)
        var notes = game.note.map { [$0] } ?? []
        var remaining = actions[...]
        game.deal()
        var final: TableSnapshot?
        while final == nil, let event = game.next() {
            if let note = game.note, notes.last != note { notes.append(note) }
            switch event {
            case .frame: break
            case .insurance: game.resolveInsurance(takes: false)
            case .play(_, let offered):
                guard let action = remaining.popFirst() else {
                    Issue.record("\(id) asked for another action")
                    return (nil, nil, notes, game.emptyTable)
                }
                #expect(offered.contains(action), "\(id): \(action) not offered in \(offered)")
                game.play(action)
            case .roundOver(let snapshot): final = snapshot
            }
            if let note = game.note, notes.last != note { notes.append(note) }
        }
        let snapshot = try #require(final)
        let hand = snapshot.userSeat?.hands.first
        return (hand?.outcome, snapshot.userSeat?.net, notes, snapshot)
    }

    @Test("The shipped rounds are in teaching order")
    func builtIn() throws {
        #expect(
            library.scenarios(inChapter: "the-game").map(\.id) == [
                "first-hand", "push", "hit", "bust", "soft-hand", "blackjack", "twenty-one", "double", "split",
                "surrender", "dealer-soft-17", "insurance", "insurance-miss", "table", "free-play",
            ])
        let curriculum = try Curriculum.builtIn()
        for scenario in library.scenarios {
            #expect(curriculum.chapter(scenario.chapter)?.isIntroduction == true, "\(scenario.id)")
        }
    }

    @Test("Each scripted round ends the way its notes say")
    func scriptedRounds() throws {
        let first = try play("first-hand", [.stand])
        #expect(first.outcome == .win && first.net == 2)
        #expect(first.snapshot.dealer.map(\.rank) == [.seven, .six, .four])

        let hit = try play("hit", [.hit, .hit])
        #expect(hit.outcome == .win && hit.net == 2)
        #expect(hit.snapshot.userSeat?.hands.first?.hand.total == 21)

        let bust = try play("bust", [.hit])
        #expect(bust.outcome == .bust && bust.net == -2)

        let soft = try play("soft-hand", [.hit, .stand])
        #expect(soft.outcome == .win)
        #expect(soft.snapshot.userSeat?.hands.first?.hand.isSoft == false)
        #expect(soft.snapshot.dealerHand.isBusted)

        // 21 in three cards pays 1 to 1: it is not a blackjack.
        let twentyOne = try play("twenty-one", [.hit])
        #expect(twentyOne.outcome == .win && twentyOne.net == 2)
        #expect(twentyOne.snapshot.userSeat?.hands.first?.hand.total == 21)

        let blackjack = try play("blackjack", [])
        #expect(blackjack.outcome == .blackjack && blackjack.net == 3)

        let double = try play("double", [.double])
        #expect(double.outcome == .win && double.net == 4)

        let surrender = try play("surrender", [.surrender])
        #expect(surrender.outcome == .surrender && surrender.net == -1)

        let push = try play("push", [.stand])
        #expect(push.outcome == .push && push.net == 0)
        #expect(push.snapshot.dealerHand.total == 18)

        let soft17 = try play("dealer-soft-17", [.stand])
        #expect(soft17.outcome == .push && soft17.net == 0)
        #expect(soft17.snapshot.dealerHand.isSoft && soft17.snapshot.dealerHand.total == 17)
    }

    @Test("A split plays two hands, each dealt a card in turn")
    func split() throws {
        let scenario = try #require(library.scenario("split"))
        var game = try IntroGame(scenario: scenario, seed: 7)
        game.deal()
        var splits = 0
        var snapshot: TableSnapshot?
        while snapshot == nil, let event = game.next() {
            switch event {
            case .play(let turn, let offered):
                if turn.handsOnSpot == 1 {
                    #expect(offered == [.split])
                    game.play(.split)
                    splits += 1
                } else {
                    game.play(.stand)
                }
            case .insurance: game.resolveInsurance(takes: false)
            case .roundOver(let final): snapshot = final
            case .frame: break
            }
        }
        #expect(splits == 1)
        #expect(snapshot?.userSeat?.hands.count == 2)
        #expect(snapshot?.userSeat?.hands.map(\.hand.cards.count) == [2, 2])
    }

    @Test("After a split the pair is parted first and only then does each hand get its card")
    func splitFrames() throws {
        let scenario = try #require(library.scenario("split"))
        var game = try IntroGame(scenario: scenario, seed: 7)
        game.deal()
        var frames: [TableSnapshot] = []
        var splitDone = false
        while let event = game.next() {
            switch event {
            case .play(let turn, _):
                if turn.handsOnSpot == 1 {
                    game.play(.split)
                    splitDone = true
                    frames = []
                } else {
                    game.play(.stand)
                }
            case .frame(let snapshot) where splitDone: frames.append(snapshot)
            case .insurance: game.resolveInsurance(takes: false)
            case .roundOver: break
            case .frame: break
            }
            if case .roundOver = event { break }
        }
        let counts = frames.compactMap { $0.userSeat?.hands.map(\.hand.cards.count) }
        #expect(counts.first == [1, 1], "The first frame after the split shows the pair parted: \(counts)")
        #expect(counts.dropFirst().first == [2, 1], "Then the first hand gets its card: \(counts)")
        #expect(counts.contains([2, 2]))
        #expect(counts.allSatisfy { $0.allSatisfy { $0 <= 2 } })
    }

    @Test("Insurance when the dealer has no blackjack costs the chip; the coach adds up each case")
    func insuranceMiss() throws {
        let scenario = try #require(library.scenario("insurance-miss"))
        func play(takes: Bool) throws -> (hand: Double?, insurance: Double?, note: String?) {
            var game = try IntroGame(scenario: scenario, seed: 2)
            game.deal()
            var final: TableSnapshot?
            while final == nil, let event = game.next() {
                switch event {
                case .insurance: game.resolveInsurance(takes: takes)
                case .play: game.play(.stand)
                case .roundOver(let snapshot): final = snapshot
                case .frame: break
                }
            }
            #expect(final?.dealerHand.isBlackjack == false)
            return (final?.userSeat?.hands.first?.net, final?.userSeat?.insuranceNet, game.note)
        }
        let insured = try play(takes: true)
        #expect(insured.hand == 2 && insured.insurance == -1)
        #expect(insured.note == "intro.insurance-miss.settled.win.insured")
        let declined = try play(takes: false)
        #expect(declined.hand == 2 && declined.insurance == nil)
        #expect(declined.note == "intro.insurance-miss.settled.win.uninsured")
    }

    @Test("With a dealer blackjack, insurance cancels the loss of the hand")
    func insuranceCancels() throws {
        let scenario = try #require(library.scenario("insurance"))
        func total(takes: Bool) throws -> (Double, String?) {
            var game = try IntroGame(scenario: scenario, seed: 2)
            game.deal()
            var final: TableSnapshot?
            while final == nil, let event = game.next() {
                if case .insurance = event { game.resolveInsurance(takes: takes) }
                if case .roundOver(let snapshot) = event { final = snapshot }
            }
            let seat = try #require(final?.userSeat)
            return ((seat.net ?? 0) + (seat.insuranceNet ?? 0), game.note)
        }
        let insured = try total(takes: true)
        #expect(insured.0 == 0 && insured.1 == "intro.insurance.settled.loss.insured")
        let declined = try total(takes: false)
        #expect(declined.0 == -2 && declined.1 == "intro.insurance.settled.loss.uninsured")
    }

    @Test("Doubling the first hand of a split gives its card first, and the second hand's card in a frame of its own")
    func doubleAfterSplitFrames() throws {
        let scenario = try #require(library.scenario("split"))
        var game = try IntroGame(scenario: scenario, seed: 7)
        game.deal()
        var frames: [TableSnapshot] = []
        var recording = false
        var doubled = false
        loop: while let event = game.next() {
            switch event {
            case .play(let turn, let offered):
                if turn.handsOnSpot == 1 {
                    game.play(.split)
                    recording = true
                } else if offered.contains(.double), !doubled {
                    doubled = true
                    game.play(.double)
                } else {
                    game.play(.stand)
                }
            case .frame(let snapshot) where recording: frames.append(snapshot)
            case .frame: break
            case .insurance: game.resolveInsurance(takes: false)
            case .roundOver(let final):
                frames.append(final)
                break loop
            }
        }
        let totals = frames.map { $0.userSeat?.hands.reduce(0) { $0 + $1.hand.cards.count } ?? 0 }
        #expect(totals.count > 3 && totals.last == 5, "Hands end with 2 + 3 cards: \(totals)")
        for (before, after) in zip(totals, totals.dropFirst()) {
            #expect(after - before <= 1, "Two cards arrived together: \(totals)")
        }
        // The extra bet goes down before the card of the doubled hand.
        let placed = frames.firstIndex { $0.userSeat?.hands.first?.isDoubleBetPlaced == true }
        let dealt = frames.firstIndex { $0.userSeat?.hands.first?.hand.isDoubled == true }
        #expect(try #require(placed) < #require(dealt))
        #expect(frames[try #require(placed)].userSeat?.hands.first?.hand.cards.count == 2)
    }

    @Test("A double puts its second bet down in a frame of its own before the card")
    func doubleFrames() throws {
        let scenario = try #require(library.scenario("double"))
        var game = try IntroGame(scenario: scenario, seed: 7)
        game.deal()
        var frames: [TableSnapshot] = []
        var acted = false
        loop: while let event = game.next() {
            switch event {
            case .play:
                acted = true
                game.play(.double)
            case .frame(let snapshot) where acted: frames.append(snapshot)
            case .frame: break
            case .insurance: game.resolveInsurance(takes: false)
            case .roundOver: break loop
            }
        }
        let hands = frames.compactMap { $0.userSeat?.hands.first }
        let placed = try #require(hands.firstIndex { $0.isDoubleBetPlaced })
        #expect(hands[placed].hand.cards.count == 2 && !hands[placed].hand.isDoubled)
        #expect(hands[placed + 1].hand.cards.count == 3 && hands[placed + 1].hand.isDoubled)
    }

    @Test("The insurance round asks, explains with its own note and settles the side bet")
    func insurance() throws {
        let scenario = try #require(library.scenario("insurance"))
        func play(takes: Bool) throws -> (net: Double?, note: String?) {
            var game = try IntroGame(scenario: scenario, seed: 2)
            game.deal()
            var asked: String?
            var final: TableSnapshot?
            while final == nil, let event = game.next() {
                switch event {
                case .insurance:
                    asked = game.note
                    game.resolveInsurance(takes: takes)
                case .play: Issue.record("The dealer has a blackjack; no play expected")
                case .roundOver(let snapshot): final = snapshot
                case .frame: break
                }
            }
            #expect(final?.dealerHand.isBlackjack == true)
            // The side bet is half the bet, paid 2 to 1 on a dealer blackjack.
            #expect(final?.userSeat?.insuranceBet == (takes ? 1 : 0))
            #expect(final?.userSeat?.insuranceNet == (takes ? 2 : nil))
            return (final?.userSeat?.hands.first?.net, asked)
        }
        let declined = try play(takes: false)
        #expect(declined.net == -2)
        #expect(declined.note == "intro.insurance.insurance")
        // The hand still loses; the insurance bet (1 unit, paid 2 to 1) is settled apart from it.
        #expect(try play(takes: true).net == -2)
    }

    @Test("The coach speaks at the cues and the first action is narrowed, later ones are not")
    func coach() throws {
        let result = try play("soft-hand", [.hit, .stand])
        #expect(
            result.notes == [
                "intro.soft-hand.start", "intro.soft-hand.dealt", "intro.soft-hand.afterHit",
                "intro.soft-hand.settled.win",
            ])

        let scenario = try #require(library.scenario("hit"))
        var game = try IntroGame(scenario: scenario, seed: 1)
        game.deal()
        var offers: [Set<PlayerAction>] = []
        while let event = game.next() {
            if case .play(_, let offered) = event {
                offers.append(offered)
                game.play(.hit)
            }
            if case .roundOver = event { break }
        }
        #expect(offers == [[.hit], [.hit, .stand]])
    }

    @Test("The table round has other players who play by the book, and the free rounds are random")
    func otherPlayers() throws {
        let table = try play("table", [.stand])
        #expect(table.snapshot.seats.count == 3 && table.snapshot.seats[1].isUser)
        #expect(table.snapshot.seats.allSatisfy { !$0.hands.isEmpty })

        let scenario = try #require(library.scenario("free-play"))
        var game = try IntroGame(scenario: scenario, seed: 3)
        var rounds = 0
        repeat {
            game.deal()
            while let event = game.next() {
                switch event {
                case .play: game.play(.stand)
                case .insurance: game.resolveInsurance(takes: false)
                case .roundOver: rounds += 1
                case .frame: break
                }
                if case .roundOver = event { break }
            }
        } while game.nextRound()
        #expect(rounds == 3)
        #expect(game.nextRound() == false)
    }

    @Test("A game is the same for the same seed")
    func seeded() throws {
        func snapshot(seed: UInt64) throws -> TableSnapshot? {
            var game = try IntroGame(scenario: try #require(library.scenario("free-play")), seed: seed)
            game.deal()
            while let event = game.next() {
                switch event {
                case .play: game.play(.stand)
                case .insurance: game.resolveInsurance(takes: false)
                case .roundOver(let snapshot): return snapshot
                case .frame: break
                }
            }
            return nil
        }
        #expect(try snapshot(seed: 5) == snapshot(seed: 5))
        #expect(try snapshot(seed: 5) != snapshot(seed: 6))
    }

    @Test("Every text key has English text in the app's String Catalog and every intro key is used")
    func stringCatalog() throws {
        let catalog = URL(filePath: #filePath)
            .appending(path: "../../../../App/BlackjackTrainer/Localizable.xcstrings").standardized
        struct Catalog: Decodable {
            struct Entry: Decodable {
                struct Localization: Decodable {
                    struct Unit: Decodable { var value: String }
                    var stringUnit: Unit?
                }
                var localizations: [String: Localization]?
            }
            var strings: [String: Entry]
        }
        let strings = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: catalog)).strings
        let keys = library.scenarios.flatMap(\.localizationKeys)
        for key in keys {
            #expect(strings[key]?.localizations?["en"]?.stringUnit?.value.isEmpty == false, "Missing text for \(key)")
        }
        let unused = Set(strings.keys.filter { $0.hasPrefix("intro.") }).subtracting(keys)
        #expect(unused.isEmpty, "Keys no scenario uses: \(unused.sorted())")
    }

    @Test("A library refuses a broken scenario")
    func validation() {
        func scenario(
            _ id: String = "a", seats: Int = 1, userSeat: Int = 0, bet: Int = 2, cards: [Card] = []
        ) -> IntroScenario {
            IntroScenario(id: id, chapter: "c", title: "t", seats: seats, userSeat: userSeat, bet: bet, cards: cards)
        }
        #expect(throws: IntroLibrary.ValidationError.duplicateID("a")) {
            try IntroLibrary(scenarios: [scenario(), scenario()])
        }
        #expect(throws: IntroLibrary.ValidationError.invalidTable(scenario: "a")) {
            try IntroLibrary(scenarios: [scenario(userSeat: 1)])
        }
        #expect(throws: IntroLibrary.ValidationError.invalidTable(scenario: "a")) {
            try IntroLibrary(scenarios: [scenario(bet: 0)])
        }
        #expect(throws: IntroLibrary.ValidationError.incompleteDeal(scenario: "a")) {
            try IntroLibrary(scenarios: [scenario(cards: [Card(.ace, .spades), Card(.king, .hearts)])])
        }
    }

    @Test("Playing every round passes the introduction; skipping it does too")
    func progress() throws {
        let curriculum = try Curriculum.builtIn()
        let intro = try #require(curriculum.chapter("the-game"))
        let basic = try #require(curriculum.chapter("basic-strategy"))
        var progress = LearnerProgress()
        #expect(curriculum.currentChapter(progress: progress)?.id == "the-game")
        #expect(!curriculum.isUnlocked(basic, progress: progress))
        guard
            case .scenario(let first)? = curriculum.nextStep(
                progress: progress, lessons: try LessonLibrary.builtIn(), scenarios: library, situations: [])
        else {
            Issue.record("Continue should start the first guided round")
            return
        }
        #expect(first.id == "first-hand")

        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let all = library.scenarios(inChapter: "the-game")
        for scenario in all.dropLast() { progress.complete(scenario, in: library, at: date) }
        #expect(progress.passedExams["the-game"] == nil)
        progress.complete(all.last!, in: library, at: date)
        #expect(progress.passedExams["the-game"] == date)
        #expect(curriculum.isUnlocked(basic, progress: progress))
        #expect(curriculum.currentChapter(progress: progress)?.id == "basic-strategy")

        var skipped = LearnerProgress()
        skipped.skipIntroduction(intro.id, at: date)
        #expect(curriculum.isUnlocked(basic, progress: skipped))

        // A player from before the introduction existed, with chapter 1 passed, is not sent back to it.
        var veteran = LearnerProgress()
        veteran.passedExams["basic-strategy"] = date
        #expect(curriculum.isPassed(intro, progress: veteran))
        #expect(curriculum.currentChapter(progress: veteran)?.id == "running-count")
        #expect(
            curriculum.status(of: intro, progress: veteran, records: [], now: date.addingTimeInterval(400 * 86_400))
                == .passed)
    }

    @Test("Progress stored before the introduction decodes with no rounds played")
    func oldProgress() throws {
        let old = try JSONEncoder().encode(LearnerProgress(seenLessons: ["a"]))
        var object = try #require(try JSONSerialization.jsonObject(with: old) as? [String: Any])
        object["completedScenarios"] = nil
        let data = try JSONSerialization.data(withJSONObject: object)
        let progress = try JSONDecoder().decode(LearnerProgress.self, from: data)
        #expect(progress.completedScenarios.isEmpty && progress.seenLessons == ["a"])
    }
}
