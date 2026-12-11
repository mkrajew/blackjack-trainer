import BlackjackCore
import Foundation
import Testing

@testable import TrainingKit

@Suite("Casino table")
struct CasinoTableDrillTests {
    typealias Table = CasinoTableDrill

    static let advisor = try! StrategyAdvisor(rules: .standard, countingSystem: "hi-lo")
    static let basic = try! StrategyAdvisor(rules: .standard, countingSystem: nil)

    func drill(level: Int = 1, rounds: Int = Table.roundsPerSession, checks: Int? = nil, seed: UInt64 = 7) -> Table {
        Table(advisor: Self.advisor, level: level, rounds: rounds, checks: checks, seed: seed)
    }

    /// What a session looked like.
    struct Played: Equatable {
        var steps: [DrillStep<Table.Question>] = []
        var questions: [Table.Question] = []
        var feedback: [Table.Feedback] = []
        var verdicts: [Bool] = []
        var settledRounds = 0
    }

    /// Plays a whole session. Every expected answer is recomputed here from an independent ``Counter`` fed with the
    /// cards the snapshots show (finished rounds and the current table), so the drill's answers are checked against
    /// the engine and not against themselves.
    /// - Parameter answer: what the user says, given the question and the right answer.
    func play(
        _ drill: inout Table,
        answer: (Table.Question, Table.Feedback) -> Table.Answer? = { $1.answer }
    ) -> Played {
        var played = Played()
        // The count of the burned cards and of every finished round since the shuffle.
        var finished = Counter(system: .hiLo, decks: 6)
        var steps = 0
        while let step = drill.nextStep() {
            steps += 1
            #expect(steps < 3_000, "A session ends")
            if steps >= 3_000 { break }
            played.steps.append(step)
            switch step {
            case .table(let snapshot, _):
                switch snapshot.notice {
                case .joined(let count):
                    finished.reset()
                    finished.count(drill.game.shoe.discards)
                    #expect(count == finished.runningCount)
                case .shuffled(let count):
                    finished.reset()
                    #expect(count == finished.runningCount)
                case nil:
                    break
                }
                if snapshot.isSettled {
                    played.settledRounds += 1
                    finished.count(Self.visible(snapshot))
                }
            case .ask(let prompt):
                let question = prompt.question
                played.questions.append(question)
                var counter = finished
                counter.count(Self.visible(question.table))
                let right = drill.evaluate(nil, to: question).feedback
                #expect(right.runningCount == counter.runningCount)
                let trueCount = TrueCount.value(
                    runningCount: counter.runningCount, cardsRemaining: question.table.tray.cardsRemaining)
                #expect(right.trueCount == trueCount)
                switch question.kind {
                case .bet:
                    #expect(question.table.dealer.isEmpty)
                    #expect(right.answer == .bet(BetRamp.standard.units(for: trueCount)))
                case .insurance:
                    #expect(question.table.dealer.first?.rank == .ace)
                    #expect(right.answer == .insurance(Self.advisor.takesInsurance(trueCount: trueCount)))
                case .play:
                    let turn = try! #require(question.turn)
                    #expect(question.table.showsHoleCard)
                    #expect(question.table.userSeat?.hands.contains { $0.isActive && $0.hand == turn.hand } == true)
                    let advice = Self.advisor.advice(
                        for: turn.hand, dealerUpCard: turn.dealerUpCard.rank, handsOnSpot: turn.handsOnSpot,
                        trueCount: trueCount)
                    #expect(right.answer == .play(advice.action))
                    #expect(turn.allowed.contains(advice.action))
                case .runningCount:
                    #expect(right.answer == .count(counter.runningCount))
                case .trueCount:
                    #expect(right.answer == .count(Double(trueCount)))
                }
                let given = answer(question, right)
                let evaluation = drill.evaluate(given, to: question)
                #expect(evaluation.correct == (given == right.answer))
                played.feedback.append(evaluation.feedback)
                played.verdicts.append(evaluation.correct)
                drill.answered(question, answer: given, correct: evaluation.correct, at: .now)
            case .show, .shuffle:
                Issue.record("The table shows tables")
            }
        }
        return played
    }

    /// Every face-up card on the table.
    static func visible(_ snapshot: TableSnapshot) -> [Card] {
        snapshot.seats.flatMap { $0.hands.flatMap(\.hand.cards) } + snapshot.dealer
    }

    @Test("The ladder follows D22 B")
    func ladder() {
        let ladder = Table.ladder
        #expect(ladder.map(\.players) == [1, 2, 3, 4, 5])
        #expect(ladder.map(\.pace) == [1500, 1200, 1000, 800, 600].map { .milliseconds($0) })
        #expect(ladder.map(\.timeLimit) == [nil, .seconds(10), .seconds(7), .seconds(5), .seconds(4)])
        #expect(ladder.map(\.hints) == [true, true, false, false, false])
        #expect(ladder.map(\.feedback) == [.immediate, .immediate, .afterRound, .afterRound, .afterSession])
        #expect(ladder.map(\.checkEvery) == [2...3, 2...4, 3...5, 3...5, 3...5])
        #expect(ladder.map(\.asksTrueCount) == [false, true, true, true, true])
        #expect(DrillKind.casinoTable.levelCount == 5)
        #expect(DrillKind.casinoTable.questionsPerSession == nil)
        #expect(
            AdaptiveConfig.standard(for: .casinoTable)
                == AdaptiveConfig(
                    window: 20, raiseAt: 18, lowerBelow: 0.7, minAnswersToLower: 10))
    }

    @Test("Every bet, play, insurance and count comes from the engine", arguments: 1...5)
    func engineAnswers(level: Int) {
        var table = drill(level: level, seed: UInt64(level) * 31)
        let played = play(&table)
        #expect(played.settledRounds == Table.roundsPerSession)
        #expect(played.verdicts.allSatisfy { $0 })
        #expect(played.questions.count { $0.kind == .bet } == Table.roundsPerSession)
        #expect(played.questions.contains { $0.kind == .play })
        let seats = played.steps.compactMap { step -> Int? in
            if case .table(let snapshot, _) = step, !snapshot.seats.isEmpty { snapshot.seats.count } else { nil }
        }
        #expect(seats.allSatisfy { $0 == Table.ladder[level - 1].players + 1 })
    }

    @Test("The same seed and answers give the same session")
    func reproducible() {
        var first = drill(level: 3, seed: 99)
        var second = drill(level: 3, seed: 99)
        #expect(play(&first) == play(&second))
        var other = drill(level: 3, seed: 100)
        var again = drill(level: 3, seed: 99)
        #expect(play(&other).steps != play(&again).steps)
    }

    @Test("The session starts with the join notice and the count so far")
    func join() throws {
        var table = drill(seed: 3)
        guard case .table(let snapshot, let duration) = table.nextStep() else {
            Issue.record("A session starts at the table")
            return
        }
        #expect(duration == nil)
        let dealt = table.game.shoe.cardsDealt
        #expect(dealt <= 6 * 52 / 2)
        var counter = Counter(system: .hiLo, decks: 6)
        counter.count(table.game.shoe.discards)
        #expect(snapshot.notice == .joined(runningCount: counter.runningCount))
        #expect(snapshot.seats.count == 2)
        #expect(snapshot.seats[Table.userSpot(players: 1)].isUser)
    }

    @Test("Wrong answers play on; no answer plays the right move")
    func wrongAnswers() {
        var standing = drill(level: 2, seed: 11)
        let played = play(&standing) { question, right in
            switch question.kind {
            case .play: .play(.stand)
            case .bet: .bet(3)
            case .insurance: .insurance(true)
            case .runningCount, .trueCount: .count(99)
            }
        }
        #expect(played.settledRounds == Table.roundsPerSession)
        #expect(played.verdicts.contains(false))
        // Every play the user made was a stand: no user hand ever got a third card from a hit.
        let bets = played.steps.compactMap { step -> Int? in
            if case .table(let snapshot, _) = step, let seat = snapshot.userSeat, !seat.hands.isEmpty {
                seat.bet
            } else {
                nil
            }
        }
        #expect(bets.allSatisfy { $0 == 3 })

        var silent = drill(level: 2, seed: 11)
        let unanswered = play(&silent) { _, _ in nil }
        #expect(unanswered.settledRounds == Table.roundsPerSession)
        #expect(unanswered.verdicts.allSatisfy { !$0 })
        var right = drill(level: 2, seed: 11)
        // With no answer the table goes on with the right moves, so the cards are those of a perfect session.
        #expect(unanswered.questions.map(\.table) == play(&right).questions.map(\.table))
    }

    @Test("Time limits by level; count checks have none")
    func timeLimits() {
        for level in 1...5 {
            var table = drill(level: level, seed: 5)
            var limits: [Table.Kind: Set<TimeLimit?>] = [:]
            var steps = 0
            while let step = table.nextStep(), steps < 1_000 {
                steps += 1
                guard case .ask(let prompt) = step else { continue }
                limits[prompt.question.kind, default: []].insert(prompt.timeLimit)
                #expect(prompt.item == prompt.question.kind.item)
                #expect(prompt.question.hints == Table.ladder[level - 1].hints)
                #expect(prompt.question.feedback == Table.ladder[level - 1].feedback)
                let right = table.evaluate(nil, to: prompt.question).feedback.answer
                table.answered(prompt.question, answer: right, correct: true, at: .now)
            }
            let limit = Table.ladder[level - 1].timeLimit.map { TimeLimit($0) }
            #expect(limits[.bet] == [limit])
            #expect(limits[.play] == [limit])
            #expect(limits[.runningCount, default: [nil]] == [nil])
            #expect(limits[.trueCount, default: [nil]] == [nil])
        }
    }

    @Test("Count checks: running count only at level 1, every 2–3 rounds; both counts from level 2")
    func checks() {
        var first = drill(level: 1, rounds: 40, seed: 21)
        let played = play(&first)
        let checks = played.questions.filter(\.kind.isCountCheck)
        #expect(checks.allSatisfy { $0.kind == .runningCount })
        let rounds = checks.map(\.round)
        #expect(rounds.first.map { (2...3).contains($0) } == true)
        #expect(zip(rounds, rounds.dropFirst()).allSatisfy { (2...3).contains($1 - $0) })

        var second = drill(level: 2, rounds: 60, seed: 22)
        let kinds = Set(play(&second).questions.map(\.kind).filter(\.isCountCheck))
        #expect(kinds == [.runningCount, .trueCount])
    }

    @Test("The exam's checks are fixed and spread over the rounds")
    func examChecks() {
        let exam = Exam(drill: .casinoTable, level: 4, questions: 20, passAt: 4, checks: 5, passShare: 0.92)
        var table = exam.casinoTable(advisor: Self.advisor, seed: 8)
        #expect(table.level == 4)
        #expect(table.rounds == 20)
        #expect(table.isExam)
        let played = play(&table)
        let rounds = played.questions.filter(\.kind.isCountCheck).map(\.round)
        #expect(rounds.count == 5)
        #expect(Set(rounds).count == 5)
        #expect(rounds.allSatisfy { (2...20).contains($0) })
        #expect(played.settledRounds == 20)
        #expect(played.questions.allSatisfy { !$0.hints && $0.feedback == .afterSession })
    }

    @Test("Delayed feedback: a round with a mistake waits on its settled frame at levels 3–4 only")
    func delayedFeedback() {
        for level in [1, 3, 5] {
            var table = drill(level: level, seed: 13)
            var waits = 0
            var mistakes = 0
            var steps = 0
            while let step = table.nextStep(), steps < 2_000 {
                steps += 1
                switch step {
                case .table(let snapshot, let duration) where snapshot.isSettled:
                    if duration == nil { waits += 1 }
                case .ask(let prompt):
                    let wrong = prompt.question.kind == .bet
                    if wrong { mistakes += 1 }
                    let right = table.evaluate(nil, to: prompt.question).feedback.answer
                    let answer: Table.Answer = wrong ? .bet(19) : right
                    table.answered(prompt.question, answer: answer, correct: !wrong, at: .now)
                default:
                    break
                }
            }
            #expect(waits == (level == 3 ? mistakes : 0))
        }
    }

    @Test("A replayed mistake is graded against the stored right answer")
    func replay() {
        var table = drill(level: 2, seed: 17)
        let played = play(&table) { question, right in question.kind == .play ? .play(.surrender) : right.answer }
        let mistakes = zip(played.questions, zip(played.feedback, played.verdicts)).filter { !$0.1.1 }
        #expect(!mistakes.isEmpty)
        for (question, (feedback, _)) in mistakes {
            #expect(question.turn != nil)
            #expect(!feedback.isRight(.play(.surrender)))
            #expect(feedback.isRight(feedback.answer))
        }
    }

    @Test("Chapter 5 exam: ≥ 92 % of bets, plays and insurance and ≥ 4 of 5 count checks")
    func examGrade() {
        let exam = Exam(drill: .casinoTable, level: 4, questions: 20, passAt: 4, checks: 5, passShare: 0.92)
        func summary(wrongOthers: Int, wrongChecks: Int, others: Int = 50, endedEarly: Bool = false)
            -> SessionSummary
        {
            func record(_ kind: Table.Kind, _ correct: Bool) -> AnswerRecord {
                AnswerRecord(
                    drill: .casinoTable, item: kind.item, correct: correct, responseTime: .seconds(1), level: 4,
                    date: .now)
            }
            let plays = (0..<others).map { record($0.isMultiple(of: 2) ? .bet : .play, $0 >= wrongOthers) }
            let checks = (0..<5).map { record($0.isMultiple(of: 2) ? .runningCount : .trueCount, $0 >= wrongChecks) }
            return SessionSummary(
                drill: .casinoTable, records: plays + checks, startLevel: 4, endLevel: 4, endedEarly: endedEarly)
        }
        #expect(exam.grade(summary(wrongOthers: 4, wrongChecks: 1), chapter: "casino-table", date: .now).passed)
        #expect(!exam.grade(summary(wrongOthers: 5, wrongChecks: 0), chapter: "casino-table", date: .now).passed)
        #expect(!exam.grade(summary(wrongOthers: 0, wrongChecks: 2), chapter: "casino-table", date: .now).passed)
        #expect(
            !exam.grade(summary(wrongOthers: 0, wrongChecks: 0, endedEarly: true), chapter: "casino-table", date: .now)
                .passed)
        let result = exam.grade(summary(wrongOthers: 2, wrongChecks: 1), chapter: "casino-table", date: .now)
        #expect(result.questions == 55)
        #expect(result.correct == 52)
        let review = ExamReview(result: result, situations: [])
        #expect(
            review.areas == [.table(.bet, missed: 1), .table(.play, missed: 1), .table(.runningCount, missed: 1)])
        #expect(review.practice == PracticeSetup(drill: .casinoTable))
    }

    @Test("An exam session at the table ends after its rounds, not after a number of answers")
    func examSession() async {
        let exam = Exam(drill: .casinoTable, level: 4, questions: 3, passAt: 1, checks: 1, passShare: 0.92)
        let session = exam.session(exam.casinoTable(advisor: Self.advisor, seed: 4), clock: ManualClock().clock)
        await session.start()
        var summary: SessionSummary?
        var rounds = 0
        for await event in session.events {
            switch event {
            case .showTable(let snapshot, _):
                if snapshot.isSettled { rounds += 1 }
                await session.advance()
            case .askQuestion:
                await session.submit(nil)
            case .answerEvaluated(let result):
                #expect(result.feedback == nil)
                await session.advance()
            case .finished(let result):
                summary = result
            case .showCards, .shuffled, .difficultyChanged:
                break
            }
        }
        #expect(rounds == 3)
        #expect(summary.map { $0.records.count > 3 } == true)
    }
}

@Suite("Table game")
struct TableGameTests {
    static let advisor = try! StrategyAdvisor(rules: .standard, countingSystem: nil)

    @Test("Frames show every card of a round once and the count follows them", arguments: 0..<20)
    func frames(seed: UInt64) {
        var game = TableGame(
            rules: .standard, system: .hiLo, advisor: Self.advisor, generator: SeededGenerator(seed: seed))
        var counter = Counter(system: .hiLo, decks: 6)
        for _ in 0..<5 {
            _ = game.shuffleIfNeeded()
            if game.counter.cardsSeen == 0 { counter.reset() }
            let before = game.shoe.discards.count
            game.startRound(spots: 4, userSpot: nil, userBet: 1)
            var cards: [Card] = []
            var frames: [TableSnapshot] = []
            loop: while true {
                switch game.step() {
                case .frame(let frame):
                    #expect(frame.snapshot.newCards == frame.cards.count)
                    cards += frame.cards
                    counter.count(frame.cards)
                    #expect(game.counter.runningCount == counter.runningCount)
                    frames.append(frame.snapshot)
                case .roundOver:
                    break loop
                case .userInsurance, .userPlay:
                    Issue.record("No user at this table")
                    break loop
                }
            }
            // The hole card is dealt before the players act but shown after, so compare the cards, not the order.
            #expect(cards.map(\.code).sorted() == game.shoe.discards.dropFirst(before).map(\.code).sorted())
            #expect(frames.count { $0.isSettled } == 1)
            #expect(frames.last?.isSettled == true)
            #expect(frames.last?.seats.allSatisfy { $0.net != nil } == true)
            #expect(frames.prefix(9).map(\.newCards) == Array(repeating: 1, count: 9))
        }
    }

    @Test("The user's turn waits for the user and plays what the user chose")
    func userTurn() {
        var game = TableGame(
            rules: .standard, system: .hiLo, advisor: Self.advisor, generator: SeededGenerator(seed: 2))
        var turns = 0
        for _ in 0..<10 {
            _ = game.shuffleIfNeeded()
            game.startRound(spots: 3, userSpot: 1, userBet: 2)
            loop: while true {
                switch game.step() {
                case .frame(let frame):
                    #expect(frame.snapshot.seats[1].isUser)
                    #expect(frame.snapshot.seats[1].bet == 2)
                case .userInsurance:
                    game.resolveInsurance(userTakes: true)
                case .userPlay(let turn):
                    turns += 1
                    #expect(turn.allowed.contains(.stand))
                    let hands = game.round?.spots[1].hands.count
                    game.perform(.stand, fallback: .hit)
                    #expect(game.round?.spots[1].hands.count == hands)
                case .roundOver:
                    break loop
                }
            }
        }
        #expect(turns > 0)
    }
}
