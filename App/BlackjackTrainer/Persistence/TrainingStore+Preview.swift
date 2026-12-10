import Foundation
import SwiftData
import TrainingKit

extension TrainingStore {
    /// An in-memory store for previews. With `samples`, it holds a week of practice: strategy flashcards on five
    /// days, Hi-Lo values and a running count session.
    static func preview(samples: Bool = true, now: Date = .now) -> TrainingStore {
        let store = TrainingStore(container: try! .training(inMemory: true))
        if samples { try! store.addSamples(now: now) }
        return store
    }

    private static let sampleSituations = [
        "hard-16-vs-T", "hard-12-vs-3", "soft-18-vs-9", "pair-8-vs-A", "hard-11-vs-6",
        "soft-17-vs-3", "pair-9-vs-7", "hard-13-vs-2", "soft-19-vs-6", "hard-10-vs-9",
    ]
    private static let sampleRanks = ["2", "3", "4", "5", "6", "7", "8", "9", "T", "J", "Q", "K", "A"]

    private func addSamples(now: Date) throws {
        for (session, daysAgo) in [6, 5, 3, 2, 0].enumerated() {
            let start = now.addingTimeInterval(-Double(daysAgo) * 86_400 - 600)
            let level = session < 2 ? 1 : 2
            var records: [AnswerRecord] = []
            for index in 0..<20 {
                let item = Self.sampleSituations[(index + session) % Self.sampleSituations.count]
                let time = Duration.milliseconds(1_700 + 110 * (index % 9))
                records.append(
                    Self.sampleAnswer(
                        .strategyFlashcards, item, correct: (index + daysAgo) % 7 != 0, time, level,
                        start.addingTimeInterval(Double(index) * 9)))
            }
            try recordSample(records, startLevel: level, endLevel: level, finishedAt: start.addingTimeInterval(190))
        }

        let valuesStart = now.addingTimeInterval(-86_400 - 1_200)
        var values: [AnswerRecord] = []
        for index in 0..<20 {
            let item = "hi-lo:" + Self.sampleRanks[index % Self.sampleRanks.count]
            let time = Duration.milliseconds(900 + 60 * (index % 5))
            values.append(
                Self.sampleAnswer(
                    .hiLoValues, item, correct: index != 11, time, 3,
                    valuesStart.addingTimeInterval(Double(index) * 3)))
        }
        try recordSample(values, startLevel: 2, endLevel: 3, finishedAt: valuesStart.addingTimeInterval(70))

        let countStart = now.addingTimeInterval(-300)
        var checks: [AnswerRecord] = []
        for index in 0..<10 {
            let time = Duration.seconds(3 + index % 3)
            checks.append(
                Self.sampleAnswer(
                    .runningCount, "running-count", correct: index != 4 && index != 8, time, 2,
                    countStart.addingTimeInterval(Double(index) * 25)))
        }
        try recordSample(checks, startLevel: 2, endLevel: 2, finishedAt: countStart.addingTimeInterval(260))
    }

    private static func sampleAnswer(
        _ drill: DrillKind,
        _ item: String,
        correct: Bool,
        _ time: Duration,
        _ level: Int,
        _ date: Date
    ) -> AnswerRecord {
        AnswerRecord(drill: drill, item: item, correct: correct, responseTime: time, level: level, date: date)
    }

    private func recordSample(_ records: [AnswerRecord], startLevel: Int, endLevel: Int, finishedAt: Date) throws {
        guard let drill = records.first?.drill else { return }
        let recent: [Bool] = records.map { (record: AnswerRecord) -> Bool in record.correct }
        let summary = SessionSummary(
            drill: drill,
            records: records,
            startLevel: startLevel,
            endLevel: endLevel,
            adaptiveState: AdaptiveController.State(level: endLevel, recent: startLevel == endLevel ? recent : [])
        )
        try record(summary, finishedAt: finishedAt)
    }
}
