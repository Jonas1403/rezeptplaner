import Core
import UIKit
import UniformTypeIdentifiers

/// Nimmt Links und Texte an und legt sie für die App ab. Jeder Weg endet in `completeRequest`.
final class ShareViewController: UIViewController {
    private static let maxTextLength = 50_000

    private var pending = PendingImport()
    private var hasStarted = false
    private var hasFinishedLoading = false

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasStarted else { return }
        hasStarted = true

        Task {
            await loadInput()
            finishLoading()
        }
        // Manche Apps liefern ihre Anhänge nie, dann gilt, was bis dahin angekommen ist.
        Task {
            try? await Task.sleep(for: .seconds(8))
            finishLoading()
        }
    }

    private func loadInput() async {
        let items = (extensionContext?.inputItems ?? []).compactMap { $0 as? NSExtensionItem }
        for item in items {
            for provider in item.attachments ?? [] {
                if pending.url == nil, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    pending.url = Self.webURL(from: await loadString(from: provider, type: .url))
                } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    addText(await loadString(from: provider, type: .plainText))
                }
            }
            if pending.text == nil { addText(item.attributedContentText?.string) }
        }
        // Manche Apps teilen einen Link nur als Text.
        if pending.url == nil, let url = Self.webURL(from: pending.text) {
            pending.url = url
            pending.text = nil
        }
    }

    private func addText(_ text: String?) {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text != pending.text else { return }
        pending.text = String([pending.text, text].compactMap { $0 }.joined(separator: "\n").prefix(Self.maxTextLength))
    }

    private func finishLoading() {
        guard !hasFinishedLoading else { return }
        hasFinishedLoading = true

        if pending.url == nil, pending.text == nil {
            showMessage("Nichts zum Speichern gefunden", "Teile einen Link oder einen Rezepttext. Bei Bildern hilft der Import in der App.")
        } else if !PendingImportStore.save(pending) {
            showMessage("Nicht übernommen", "Der Inhalt konnte nicht gespeichert werden. Kopiere ihn und füge ihn in der App ein.")
        } else {
            showMessage("Rezept übernommen", "Öffne Rezeptplaner, um es zu prüfen und zu speichern.")
        }
    }

    private func showMessage(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        let context = extensionContext
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            context?.completeRequest(returningItems: nil)
        })
        present(alert, animated: true)
    }

    /// Liest den Anhang als Text, egal ob er als URL, String oder Data ankommt.
    private func loadString(from provider: NSItemProvider, type: UTType) async -> String? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { @Sendable item, _ in
                continuation.resume(returning: Self.string(from: item))
            }
        }
    }

    private nonisolated static func string(from item: (any NSSecureCoding)?) -> String? {
        switch item {
        case let url as URL: url.absoluteString
        case let text as String: text
        case let text as NSAttributedString: text.string
        case let data as Data: String(data: data, encoding: .utf8)
        default: nil
        }
    }

    private static func webURL(from text: String?) -> URL? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.contains(where: \.isWhitespace),
              let url = URL(string: text), ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host() != nil else { return nil }
        return url
    }
}
