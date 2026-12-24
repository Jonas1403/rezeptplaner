import Accessibility
import Core
import DesignSystem
import Foundation
import SwiftUI

/// Kochmodus: ein Schritt pro Seite. Der Aufrufer stellt den `NavigationStack`.
public struct CookModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("showsMonsieurCuisine") private var showsMonsieurCuisine = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Index des Schritts, `stepCount` steht für den Abschluss. Beim Wechsel sind kurz zwei Seiten da, ein `Bool` könnte sie nicht unterscheiden.
    @AccessibilityFocusState private var focusedStep: Int?
    @State private var progress: CookProgress
    @State private var direction = MotionDirection.forward
    @State private var showsIngredients = false
    @State private var finishedTimerCount = 0
    /// Läufe, deren Ablauf noch zu melden ist. Überdauert den Neustart von `announceFinishedTimers`.
    @State private var awaitedRuns: Set<UUID> = []

    private let recipe: Recipe
    private let servings: Int
    private let store = CookTimerStore.shared

    /// - Parameters:
    ///   - servings: Portionen für die Zutatenliste, sonst die des Rezepts.
    ///   - initialStep: 0-basiert, wird auf einen vorhandenen Schritt begrenzt.
    public init(recipe: Recipe, servings: Int? = nil, initialStep: Int = 0) {
        self.recipe = recipe
        self.servings = max(1, servings ?? recipe.servings)
        _progress = State(initialValue: CookProgress(stepCount: recipe.steps.count, initialStep: initialStep))
    }

    public var body: some View {
        content
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarVisibility(.hidden, for: .tabBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Zutaten", systemImage: "list.bullet") { showsIngredients = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Optionen", systemImage: "ellipsis") {
                        Toggle("Monsieur-Cuisine-Hinweise", isOn: $showsMonsieurCuisine)
                    }
                }
            }
            .sheet(isPresented: $showsIngredients) {
                CookIngredientsView(ingredients: recipe.ingredients, originalServings: recipe.servings, servings: servings)
            }
            .keepScreenOn()
            .sensoryFeedback(.success, trigger: finishedTimerCount)
            .task(id: runningEnds) { await announceFinishedTimers() }
            #if DEBUG
            .onAppear(perform: applyScreenshotArguments)
            #endif
            .onDisappear { store.removeFinished(among: stepIDs) }
    }

    @ViewBuilder private var content: some View {
        if recipe.steps.isEmpty {
            EmptyState(
                "Keine Schritte",
                systemImage: "list.number",
                message: "Dieses Rezept hat noch keine Zubereitungsschritte. Ergänze sie beim Bearbeiten des Rezepts."
            )
        } else {
            ZStack {
                if progress.isFinished {
                    EmptyState(
                        "Guten Appetit!",
                        systemImage: "fork.knife",
                        message: "Du hast alle Schritte geschafft.",
                        actionTitle: "Kochmodus beenden",
                        bouncesOnAppear: true
                    ) { dismiss() }
                        .accessibilityFocused($focusedStep, equals: progress.stepCount)
                        .directionalTransition(direction)
                } else if recipe.steps.indices.contains(progress.index) {
                    stepPage(recipe.steps[progress.index], index: progress.index)
                        // Neuer Schritt: wieder oben beginnen und die Karte einklappen.
                        .id(progress.index)
                        .directionalTransition(direction)
                }
            }
            // Bei „Bewegung reduzieren“ blendet nur die Seite über, alles andere springt.
            .transaction(value: progress.index) { if reduceMotion { $0.animation = Motion.standard } }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColor.background)
            .safeAreaBar(edge: .top) { progressBar }
            .safeAreaBar(edge: .bottom) { bottomBar }
        }
    }

    /// Steht außerhalb der Seite, sonst könnte der Balken beim Schrittwechsel nicht wachsen.
    @ViewBuilder private var progressBar: some View {
        if !progress.isFinished {
            ProgressView(value: Double(progress.index + 1), total: Double(progress.stepCount))
                .animation(reduceMotion ? nil : Motion.standard, value: progress.index)
                .padding(.horizontal, Spacing.large)
                .padding(.vertical, Spacing.small)
                .accessibilityHidden(true)
        }
    }

    private func stepPage(_ step: RecipeStep, index: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xLarge) {
                StepView(number: index + 1, total: progress.stepCount, text: step.text, prominence: .cooking)
                    .accessibilityFocused($focusedStep, equals: index)
                if let seconds = timerSeconds(for: step) {
                    StepTimerView(
                        id: step.id,
                        recipeTitle: recipe.title,
                        stepNumber: index + 1,
                        seconds: seconds,
                        store: store
                    )
                }
                if showsMonsieurCuisine, let advice = MonsieurCuisineAdvice(step: step) {
                    MonsieurCuisineCard(advice: advice)
                }
            }
            .padding(Spacing.large)
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            ZStack {
                if !otherTimers.isEmpty {
                    OtherTimersView(entries: otherTimers) { index in
                        move { $0.go(to: index) }
                    }
                    .padding(.bottom, Spacing.small)
                    .transition(.timerBar(reduceMotion: reduceMotion))
                }
            }
            .transaction(value: otherTimers.map(\.id)) { if reduceMotion { $0.animation = Motion.standard } }
            HStack(spacing: Spacing.medium) {
                if progress.canGoBack {
                    Button {
                        move { $0.goBack() }
                    } label: {
                        if dynamicTypeSize.isAccessibilitySize {
                            Image(systemName: "chevron.backward")
                                .accessibilityLabel("Zurück")
                        } else {
                            Label("Zurück", systemImage: "chevron.backward")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .accessibilityHint("Zeigt den vorigen Schritt.")
                }
                if !progress.isFinished {
                    Button {
                        move { $0.advance() }
                    } label: {
                        Label(
                            progress.isLastStep ? "Fertig" : "Weiter",
                            systemImage: progress.isLastStep ? "checkmark" : "chevron.forward"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .primaryActionStyle()
                }
            }
        }
        .animation(reduceMotion ? nil : Motion.standard, value: otherTimers.map(\.id))
        .padding(.horizontal, Spacing.large)
        .padding(.vertical, Spacing.small)
        // Der rote Button scheint sonst durch das halbhohe Sheet. Nur unsichtbar, damit der Schritt nicht springt.
        .opacity(showsIngredients ? 0 : 1)
    }

    private func move(_ change: (inout CookProgress) -> Void) {
        var next = progress
        change(&next)
        // Vor der Animation, damit die neue Seite schon aus der richtigen Richtung kommt.
        direction = next.index < progress.index || progress.isFinished ? .backward : .forward
        withAnimation(reduceMotion ? nil : Motion.standard) { progress = next }
        // Erst nach dem Aufbau des neuen Schritts, sonst findet VoiceOver das Ziel nicht.
        Task { focusedStep = progress.index }
    }

    // MARK: Timer

    #if DEBUG
    /// Zustände für CI-Screenshots: `-screenshotTimer running|paused|finished` für den aktuellen Schritt,
    /// `-showIngredientsSheet YES` und `-showCookingFinished YES`.
    private func applyScreenshotArguments() {
        let defaults = UserDefaults.standard
        if let state = defaults.string(forKey: "screenshotTimer").flatMap(CookTimerStore.ScreenshotState.init(rawValue:)),
           recipe.steps.indices.contains(progress.index),
           let seconds = timerSeconds(for: recipe.steps[progress.index]) {
            store.placeForScreenshot(id: recipe.steps[progress.index].id, title: recipe.title, seconds: seconds, state: state)
        }
        if defaults.bool(forKey: "showIngredientsSheet") {
            showsIngredients = true
        }
        if defaults.bool(forKey: "showCookingFinished") {
            progress = CookProgress(stepCount: recipe.steps.count, initialStep: recipe.steps.count - 1)
            progress.advance()
        }
    }
    #endif

    private var stepIDs: Set<UUID> {
        Set(recipe.steps.map(\.id))
    }

    private func timerSeconds(for step: RecipeStep) -> Int? {
        step.timerSeconds.flatMap { $0 > 0 ? $0 : nil }
    }

    private var otherTimers: [OtherTimersView.Entry] {
        recipe.steps.enumerated().compactMap { index, step in
            guard index != progress.index, let timer = store.timer(for: step.id) else { return nil }
            return OtherTimersView.Entry(timer: timer, stepIndex: index)
        }
    }

    private var runningEnds: [UUID: Date] {
        recipeTimers.reduce(into: [:]) { $0[$1.runID] = $1.end }
    }

    private var recipeTimers: [CookTimer] {
        let ids = stepIDs
        return store.timers.filter { ids.contains($0.id) }
    }

    /// Wartet auf die laufenden Timer dieses Rezepts und meldet jeden Ablauf einmal per VoiceOver.
    /// Haptik gibt es nur ohne System-Timer, der bringt seine eigene mit.
    private func announceFinishedTimers() async {
        while true {
            let now = Date.now
            let timers = recipeTimers
            let finished = timers.filter { $0.isFinished(at: now) && awaitedRuns.contains($0.runID) }
            awaitedRuns = Set(timers.filter { $0.isRunning(at: now) }.map(\.runID))
            if !finished.isEmpty {
                if finished.contains(where: { $0.delivery != .alarm }) { finishedTimerCount += 1 }
                let steps = recipe.steps.indices
                    .filter { index in finished.contains { $0.id == recipe.steps[index].id } }
                    .map { "Schritt \($0 + 1)" }
                    .joined(separator: " und ")
                AccessibilityNotification.Announcement("Timer abgelaufen: \(steps)").post()
            }
            guard let next = timers.compactMap(\.end).filter({ $0 > now }).min() else { return }
            do {
                try await Task.sleep(for: .seconds(next.timeIntervalSince(now) + 0.1))
            } catch {
                return
            }
        }
    }
}

#Preview {
    NavigationStack {
        CookModeView(recipe: Recipe(draft: DemoData.drafts[0]), initialStep: 1)
    }
}
