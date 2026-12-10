import Foundation
import SwiftData

/// Version 1 of the stored training data (D6: on the device only).
///
/// Answers are rows, so statistics, the streak and "needs review" can query them by drill and date. Mastery,
/// highest levels, passed exams and the adaptive state of each drill are TrainingKit values that are always read and
/// written whole, so one ``StoredProgress`` row keeps them as JSON.
///
/// A change to these models needs a new `VersionedSchema` and a stage in ``TrainingMigrationPlan``; never edit a
/// shipped version.
nonisolated enum TrainingSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [StoredSession.self, StoredAnswer.self, StoredExam.self, StoredProgress.self]
    }

    /// A finished practice session or exam.
    @Model
    final class StoredSession {
        /// `DrillKind` raw value.
        var drill: String
        /// The first answer's date, or the finish date for a session without answers.
        var startedAt: Date
        var finishedAt: Date
        var startLevel: Int
        var endLevel: Int
        /// The user left before the last question.
        var endedEarly: Bool
        /// The chapter id when the session was that chapter's exam.
        var examChapter: String?
        @Relationship(deleteRule: .cascade, inverse: \StoredAnswer.session)
        var answers: [StoredAnswer] = []

        init(
            drill: String,
            startedAt: Date,
            finishedAt: Date,
            startLevel: Int,
            endLevel: Int,
            endedEarly: Bool,
            examChapter: String?
        ) {
            self.drill = drill
            self.startedAt = startedAt
            self.finishedAt = finishedAt
            self.startLevel = startLevel
            self.endLevel = endLevel
            self.endedEarly = endedEarly
            self.examChapter = examChapter
        }
    }

    /// One answered or missed question (TrainingKit's `AnswerRecord`).
    @Model
    final class StoredAnswer {
        /// `DrillKind` raw value.
        var drill: String
        /// The trained item, e.g. `hard-16-vs-T` or `hi-lo:K`.
        var item: String
        var correct: Bool
        var timedOut: Bool
        /// Seconds.
        var responseTime: Double
        var level: Int
        var date: Date
        var session: StoredSession?

        init(
            drill: String,
            item: String,
            correct: Bool,
            timedOut: Bool,
            responseTime: Double,
            level: Int,
            date: Date
        ) {
            self.drill = drill
            self.item = item
            self.correct = correct
            self.timedOut = timedOut
            self.responseTime = responseTime
            self.level = level
            self.date = date
        }
    }

    /// An exam result (TrainingKit's `ExamResult`), passed or not yet.
    @Model
    final class StoredExam {
        var chapter: String
        var passed: Bool
        var correct: Int
        var questions: Int
        var date: Date
        /// Items answered wrong or not in time, in order.
        var mistakes: [String]

        init(chapter: String, passed: Bool, correct: Int, questions: Int, date: Date, mistakes: [String]) {
            self.chapter = chapter
            self.passed = passed
            self.correct = correct
            self.questions = questions
            self.date = date
            self.mistakes = mistakes
        }
    }

    /// The single row with the learner's state.
    @Model
    final class StoredProgress {
        /// JSON of TrainingKit's `LearnerProgress`: mastery, highest levels, passed exams.
        var learnerProgress: Data
        /// JSON of `[DrillKind: AdaptiveController.State]`: each drill's level and recent answers.
        var adaptiveStates: Data

        init(learnerProgress: Data, adaptiveStates: Data) {
            self.learnerProgress = learnerProgress
            self.adaptiveStates = adaptiveStates
        }
    }
}

typealias StoredSession = TrainingSchemaV1.StoredSession
typealias StoredAnswer = TrainingSchemaV1.StoredAnswer
typealias StoredExam = TrainingSchemaV1.StoredExam
typealias StoredProgress = TrainingSchemaV1.StoredProgress

/// How stored training data moves between schema versions. Only version 1 exists so far.
nonisolated enum TrainingMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [TrainingSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

extension ModelContainer {
    /// The container for training data: on disk in the app, in memory for previews and tests.
    static func training(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: TrainingSchemaV1.self)
        let configuration = ModelConfiguration("Training", schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, migrationPlan: TrainingMigrationPlan.self, configurations: configuration)
    }
}
