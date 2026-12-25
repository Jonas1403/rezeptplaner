import Core
import DesignSystem
import SwiftUI
import UIKit

/// Import als Sheet mit eigenem `NavigationStack`: Eingabe, Laden, Fehler und Vorschau vor dem Speichern.
public struct ImportView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: ImportModel
    @State private var asksToDiscard = false

    public init(pending: PendingImport?) {
        _model = State(initialValue: ImportModel(pending: pending))
    }

    public var body: some View {
        NavigationStack {
            content
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Schließen", systemImage: "xmark") {
                            if model.hasUnsavedChanges { asksToDiscard = true } else { dismiss() }
                        }
                    }
                }
        }
        .interactiveDismissDisabled(model.hasUnsavedChanges)
        .alert("Import verwerfen?", isPresented: $asksToDiscard) {
            Button("Verwerfen", role: .destructive) { dismiss() }
            if model.phase == .preview {
                Button("Zurück zur Eingabe") { model.returnToInput() }
            }
            Button("Weiter bearbeiten", role: .cancel) {}
        } message: {
            Text("Das Rezept ist noch nicht gespeichert.")
        }
        .task { model.startIfPending() }
        .onDisappear { model.cancel() }
        .onChange(of: model.phase) { UIAccessibility.post(notification: .screenChanged, argument: nil) }
    }

    /// Zur Eingabe geht es immer zurück, zu allem anderen vorwärts. Die Richtung hängt deshalb nur vom Ziel ab.
    private var content: some View {
        ZStack {
            switch model.phase {
            case .input:
                ImportInputView(model: model)
                    .directionalTransition(.backward)
            case .loading:
                LoadingState("Rezept wird gelesen …", systemImage: "text.viewfinder")
                    .safeAreaInset(edge: .bottom) {
                        secondaryButton("Import abbrechen") { model.cancelLoading() }
                    }
                    .directionalTransition(.forward)
            case .failed(let error):
                failure(error)
                    .directionalTransition(.forward)
            case .preview:
                ImportPreviewView(draft: $model.draft)
                    .directionalTransition(.forward)
            }
        }
        // Bei „Bewegung reduzieren“ überblendet der Baustein nur.
        .animation(Motion.standard, value: model.phase)
        // Außerhalb der Seiten, weil beim Übergang kurz zwei davon da sind.
        .navigationTitle(title)
    }

    private var title: String {
        switch model.phase {
        case .input, .loading, .failed: "Rezept hinzufügen"
        case .preview: model.isManual ? "Neues Rezept" : "Prüfen"
        }
    }

    @ViewBuilder
    private func failure(_ error: ImportError) -> some View {
        if error.isRetryable {
            scrollable(error, retryTitle: "Erneut versuchen") { model.retry() }
                .safeAreaInset(edge: .bottom) {
                    secondaryButton("Zurück zur Eingabe") { model.returnToInput() }
                }
        } else {
            scrollable(error, retryTitle: "Zurück zur Eingabe") { model.returnToInput() }
        }
    }

    /// Bei sehr großer Schrift passt die Meldung nicht mehr auf den Bildschirm und wird scrollbar.
    private func scrollable(_ error: ImportError, retryTitle: String, action: @escaping () -> Void) -> some View {
        let state = ErrorState(
            error.errorDescription ?? "Der Import hat nicht geklappt.",
            message: error.recoverySuggestion ?? "",
            retryTitle: retryTitle,
            retry: action
        )
        return ViewThatFits(in: .vertical) {
            state
            ScrollView { state.padding(.vertical, Spacing.large) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .controlSize(.large)
            .padding(Spacing.large)
    }
}

#Preview {
    ImportView(pending: nil)
}
