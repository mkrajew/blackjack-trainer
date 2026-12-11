import DesignSystem
import SwiftUI
import TrainingKit

/// The casino table's part of the session summary (D22 C2): count accuracy, wrong plays and wrong bets.
struct TableBreakdown: View {
    let records: [AnswerRecord]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            row(
                systemImage: "number",
                title: String(localized: "Count accuracy", comment: "Casino table summary row"),
                value: share(of: [.runningCount, .trueCount]))
            row(
                systemImage: CasinoTableDrill.Kind.play.systemImage,
                title: String(localized: "Wrong plays", comment: "Casino table summary row"),
                value: wrong(of: [.play, .insurance]))
            row(
                systemImage: CasinoTableDrill.Kind.bet.systemImage,
                title: String(localized: "Wrong bets", comment: "Casino table summary row"),
                value: wrong(of: [.bet]))
        }
    }

    private func records(of kinds: Set<CasinoTableDrill.Kind>) -> [AnswerRecord] {
        records.filter { CasinoTableDrill.Kind(item: $0.item).map(kinds.contains) == true }
    }

    /// "3 of 4 right", or "No checks" for a session without any.
    private func share(of kinds: Set<CasinoTableDrill.Kind>) -> String {
        let asked = records(of: kinds)
        guard !asked.isEmpty else {
            return String(localized: "No checks", comment: "Casino table summary: no count checks in the session")
        }
        return String(
            localized: "\(asked.count { $0.correct }) of \(asked.count) right",
            comment: "Casino table summary, e.g. '3 of 4 right'")
    }

    /// "2 of 24".
    private func wrong(of kinds: Set<CasinoTableDrill.Kind>) -> String {
        let asked = records(of: kinds)
        return String(
            localized: "\(asked.count { !$0.correct }) of \(asked.count)",
            comment: "Casino table summary: wrong answers of all, e.g. '2 of 24'")
    }

    private func row(systemImage: String, title: String, value: String) -> some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: systemImage)
                .font(.headline)
                .foregroundStyle(Palette.accent)
                .frame(width: 34, height: 34)
                .background(Palette.accentSoft, in: .rect(cornerRadius: Radius.s, style: .continuous))
                .accessibilityHidden(true)
            Text(title)
                .textRole(.rowTitle)
                .foregroundStyle(Palette.textPrimary)
            Spacer()
            Text(value)
                .textRole(.secondary)
                .monospacedDigit()
                .foregroundStyle(Palette.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Table breakdown") {
    let kinds: [(CasinoTableDrill.Kind, Bool)] = [
        (.bet, true), (.play, true), (.play, false), (.runningCount, true), (.bet, false), (.play, true),
        (.trueCount, false), (.insurance, true),
    ]
    TableBreakdown(
        records: kinds.map { kind, correct in
            AnswerRecord(
                drill: .casinoTable, item: kind.item, correct: correct, responseTime: .seconds(2), level: 2,
                date: .now)
        }
    )
    .padding()
}
