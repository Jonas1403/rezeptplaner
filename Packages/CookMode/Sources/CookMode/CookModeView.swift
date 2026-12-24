import Accessibility
import Core
import DesignSystem
import Foundation
import SwiftUI

/// Kochmodus: ein Schritt pro Seite. Der Aufrufer stellt den `NavigationStack`.
public struct CookModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("showsMonsieurCuisine") private var showsMonsieurCuisine = true
    @AccessibilityFocusState private var isStepFocused: Bool
    @State private var progress: CookProgress
    @State private var showsIngredients = false
    @State private var finishedTimerCount = 0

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
            .onChange(of: scenePhase) { _, phase in
                // Zurück aus den Einstellungen: Mitteilungen könnten jetzt erlaubt sein.
                if phase == .active { Task { await store.retryNotifications() } }
            }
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
        } else if progress.isFinished {
            EmptyState(
                "Guten Appetit!",
                systemImage: "fork.knife",
                message: "Du hast alle Schritte geschafft.",
                actionTitle: "Kochmodus beenden"
            ) { dismiss() }
                .safeAreaBar(edge: .bottom) { bottomBar }
        } else if recipe.steps.indices.contains(progress.index) {
            stepPage(recipe.steps[progress.index])
                .safeAreaBar(edge: .bottom) { bottomBar }
        }
    }

    private func stepPage(_ step: RecipeStep) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xLarge) {
                ProgressView(value: Double(progress.index + 1), total: Double(progress.stepCount))
                    .accessibilityHidden(true)
                StepView(number: progress.index + 1, total: progress.stepCount, text: step.text, prominence: .cooking)
                    .accessibilityFocused($isStepFocused)
                if let seconds = timerSeconds(for: step) {
                    StepTimerView(
                        id: step.id,
                        title: "\(recipe.title), Schritt \(progress.index + 1)",
                        seconds: seconds,
                        store: store
                    )
                }
                if showsMonsieurCuisine {
                    MonsieurCuisineCard(step: step)
                }
            }
            .padding(Spacing.large)
        }
        // Neuer Schritt: wieder oben beginnen und die Karte einklappen.
        .id(progress.index)
        .background(AppColor.background)
    }

    private var bottomBar: some View {
        VStack(spacing: Spacing.small) {
            if !otherTimers.isEmpty {
                OtherTimersView(entries: otherTimers) { index in
                    move { $0.go(to: index) }
                }
            }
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
        .padding(.horizontal, Spacing.large)
        .padding(.vertical, Spacing.small)
        // Der rote Button scheint sonst durch das halbhohe Sheet. Nur unsichtbar, damit der Schritt nicht springt.
        .opacity(showsIngredients ? 0 : 1)
    }

    private func move(_ change: (inout CookProgress) -> Void) {
        change(&progress)
        // Erst nach dem Aufbau des neuen Schritts, sonst findet VoiceOver das Ziel nicht.
        Task { isStepFocused = true }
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
        let ids = stepIDs
        return store.timers.reduce(into: [:]) { ends, timer in
            if ids.contains(timer.id), let end = timer.end { ends[timer.id] = end }
        }
    }

    /// Wartet auf die laufenden Timer dieses Rezepts und meldet jeden Ablauf einmal per Haptik und VoiceOver.
    private func announceFinishedTimers() async {
        var pending = runningEnds.filter { $0.value > .now }
        while let next = pending.values.min() {
            do {
                try await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow) + 0.1))
            } catch {
                return
            }
            let finished = pending.filter { $0.value <= .now }
            guard !finished.isEmpty else { continue }
            pending = pending.filter { $0.value > .now }
            finishedTimerCount += 1
            let steps = recipe.steps.indices
                .filter { finished[recipe.steps[$0].id] != nil }
                .map { "Schritt \($0 + 1)" }
                .joined(separator: " und ")
            AccessibilityNotification.Announcement("Timer abgelaufen: \(steps)").post()
        }
    }
}

#Preview {
    NavigationStack {
        CookModeView(recipe: Recipe(draft: DemoData.drafts[0]), initialStep: 1)
    }
}
