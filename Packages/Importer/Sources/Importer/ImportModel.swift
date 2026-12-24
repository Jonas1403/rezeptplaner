import Core
import Foundation
import Observation

/// Ablauf des Imports: Eingabe, Laden, Fehler oder Vorschau.
@MainActor
@Observable
final class ImportModel {
    enum Phase: Equatable {
        case input, loading, preview
        case failed(ImportError)
    }

    typealias SourceProvider = @Sendable () async throws -> ImportSource

    private(set) var phase: Phase
    /// Link oder Rezepttext. Bleibt bei Fehlern und nach dem Abbrechen erhalten.
    var input: String
    var draft = PreviewDraft()

    @ObservationIgnored private(set) var task: Task<Void, Never>?
    @ObservationIgnored private var lastSource: SourceProvider?
    @ObservationIgnored private var startsAutomatically: Bool
    /// Eine unveränderte leere Vorlage darf ohne Rückfrage geschlossen werden, ein Import nicht.
    @ObservationIgnored private var untouchedDraft: PreviewDraft?
    @ObservationIgnored private let importer: RecipeImporter

    init(pending: PendingImport?, importer: RecipeImporter = RecipeImporter()) {
        // Der Link steht vorn, damit er als Quelle gilt, auch wenn der Text weitere Links enthält.
        input = [pending?.url?.absoluteString, pending?.text].compactMap { $0 }.joined(separator: "\n")
        startsAutomatically = pending != nil
        phase = .input
        self.importer = importer
        startsAutomatically = startsAutomatically && canImport
        if startsAutomatically { phase = .loading }
    }

    var canImport: Bool { input.contains { !$0.isWhitespace } }

    var isManual: Bool { untouchedDraft != nil }

    var hasUnsavedChanges: Bool {
        switch phase {
        case .preview: draft != untouchedDraft
        case .input, .loading, .failed: canImport
        }
    }

    /// Startet einen geteilten Import genau einmal, auch wenn die Ansicht erneut erscheint.
    func startIfPending() {
        guard startsAutomatically else { return }
        startsAutomatically = false
        importInput()
    }

    func importInput() {
        guard canImport else { return }
        let source = Self.source(from: input)
        start { source }
    }

    func start(_ provider: @escaping SourceProvider) {
        task?.cancel()
        lastSource = provider
        phase = .loading
        task = Task { [importer] in
            do {
                let result = try await importer.importResult(from: try await provider())
                guard !Task.isCancelled else { return }
                draft = PreviewDraft(result)
                untouchedDraft = nil
                phase = .preview
            } catch {
                guard !Task.isCancelled else { return }
                phase = error is CancellationError ? .input : .failed(error as? ImportError ?? .connectionFailed)
            }
        }
    }

    func retry() {
        if let lastSource { start(lastSource) } else { returnToInput() }
    }

    /// Bricht einen laufenden Import ab und zeigt wieder die Eingabe.
    func returnToInput() {
        cancel()
        phase = .input
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    func createManually() {
        cancel()
        draft = PreviewDraft()
        untouchedDraft = draft
        phase = .preview
    }

    func paste(_ text: String) {
        input = canImport ? "\(input)\n\(text)" : text
    }

    /// Ein einzelnes Wort mit Punkt gilt als Link, auch ohne "https://".
    static func source(from input: String) -> ImportSource {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains(where: \.isWhitespace) {
            if text.contains("://"), let url = URL(string: text) { return .url(url) }
            if text.wholeMatch(of: /[\p{L}\d-]+(?:\.[\p{L}\d-]+)*\.\p{L}{2,}(?:\/.*)?/) != nil, let url = URL(string: "https://\(text)") {
                return .url(url)
            }
        }
        return .text(text, sourceURL: nil)
    }
}

extension ImportError {
    /// Lohnt sich ein zweiter Versuch mit derselben Eingabe?
    var isRetryable: Bool {
        switch self {
        case .offline, .timeout, .connectionFailed, .serverError: true
        default: false
        }
    }
}
