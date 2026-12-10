import DesignSystem
import SwiftUI
import TrainingKit

/// The settings of one practice session: the adaptive level or a fixed one, and for flashcards which hands.
struct PracticeSettingsSheet: View {
    let stored: AdaptiveController.State?
    let onStart: (PracticeSetup) -> Void

    @State private var setup: PracticeSetup
    @State private var fixedLevel: Int
    @Environment(\.dismiss) private var dismiss

    init(setup: PracticeSetup, stored: AdaptiveController.State?, onStart: @escaping (PracticeSetup) -> Void) {
        self.stored = stored
        self.onStart = onStart
        _setup = State(initialValue: setup)
        _fixedLevel = State(initialValue: setup.startLevel(stored: stored))
    }

    private var drill: DrillKind { setup.drill }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(drill.summary)
                        .foregroundStyle(Palette.textSecondary)
                }
                levelSection
                if drill == .strategyFlashcards {
                    handsSection
                }
            }
            .navigationTitle(Text(drill.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    onStart(setup)
                } label: {
                    Text("Start", comment: "Starts a practice session")
                }
                .buttonStyle(.primary)
                .disabled(setup.categories?.isEmpty == true)
                .padding(Spacing.m)
                .background(Palette.background)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var isAdaptive: Binding<Bool> {
        Binding {
            setup.isAdaptive
        } set: { adaptive in
            setup.level = adaptive ? .adaptive : .fixed(fixedLevel)
        }
    }

    private var levelSection: some View {
        Section {
            Picker(selection: isAdaptive) {
                Text("Adaptive", comment: "Practice setting: the level follows the user's answers").tag(true)
                Text("Fixed", comment: "Practice setting: the user picks the level").tag(false)
            } label: {
                Text("Level", comment: "Practice setting: how the level is chosen")
            }
            .pickerStyle(.segmented)
            if setup.isAdaptive {
                LabeledContent {
                    Text(drill.levelDescription(setup.startLevel(stored: stored)))
                } label: {
                    Text(
                        "Level \(setup.startLevel(stored: stored)) of \(drill.levelCount)",
                        comment: "Practice setting: the stored adaptive level, e.g. 'Level 2 of 5'")
                }
            } else {
                Stepper(value: $fixedLevel, in: 1...drill.levelCount) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            "Level \(fixedLevel) of \(drill.levelCount)",
                            comment: "Practice setting: the fixed level, e.g. 'Level 4 of 5'")
                        Text(drill.levelDescription(fixedLevel))
                            .textRole(.footnote)
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .onChange(of: fixedLevel) { _, level in setup.level = .fixed(level) }
            }
        } header: {
            Text("Difficulty", comment: "Practice settings section")
        } footer: {
            if setup.isAdaptive {
                Text(
                    "Starts where you left off and moves with your answers.",
                    comment: "Practice settings: explains the adaptive level")
            } else {
                Text(
                    "Your answers still count for mastery, but your level does not change.",
                    comment: "Practice settings: explains a fixed level")
            }
        }
    }

    private var handsSection: some View {
        Section {
            Toggle(isOn: progressiveHands) {
                Text("As you master them", comment: "Flashcard setting: categories join one by one")
            }
            if let categories = setup.categories {
                ForEach(StrategySituation.Category.allCases, id: \.self) { category in
                    Toggle(isOn: categoryBinding(category, in: categories)) {
                        Text(category.title)
                    }
                }
            }
        } header: {
            Text("Hands", comment: "Practice settings section: which flashcard hands to ask")
        } footer: {
            if setup.categories == nil {
                Text(
                    "Hard hands first; soft hands, pairs and surrender join as you master the ones before.",
                    comment: "Practice settings: explains progressive flashcard categories")
            } else if setup.categories?.isEmpty == true {
                Text("Pick at least one kind of hand.", comment: "Practice settings: no flashcard category chosen")
            }
        }
    }

    private var progressiveHands: Binding<Bool> {
        Binding {
            setup.categories == nil
        } set: { progressive in
            setup.categories = progressive ? nil : Set(StrategySituation.Category.allCases)
        }
    }

    private func categoryBinding(
        _ category: StrategySituation.Category,
        in categories: Set<StrategySituation.Category>
    ) -> Binding<Bool> {
        Binding {
            categories.contains(category)
        } set: { isOn in
            var updated = setup.categories ?? []
            if isOn { updated.insert(category) } else { updated.remove(category) }
            setup.categories = updated
        }
    }
}

#Preview("Flashcards") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            PracticeSettingsSheet(
                setup: PracticeSetup(drill: .strategyFlashcards, categories: [.soft, .pairs]),
                stored: AdaptiveController.State(level: 2)
            ) { _ in }
        }
}

#Preview("Running count, fixed level, dark") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            PracticeSettingsSheet(
                setup: PracticeSetup(drill: .runningCount, level: .fixed(6)),
                stored: AdaptiveController.State(level: 3)
            ) { _ in }
        }
        .preferredColorScheme(.dark)
}
