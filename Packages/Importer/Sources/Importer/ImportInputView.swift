import Core
import DesignSystem
import PhotosUI
import SwiftUI

/// Auswahl der Quelle: Link oder Text, Screenshot oder ein leeres Rezept.
struct ImportInputView: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Bindable var model: ImportModel
    @FocusState private var isInputFocused: Bool
    @State private var photo: PhotosPickerItem?

    var body: some View {
        Form {
            Section {
                TextField("Link oder Rezepttext", text: $model.input, axis: .vertical)
                    .lineLimit(3...10)
                    .autocorrectionDisabled()
                    .focused($isInputFocused)
                    .frame(minHeight: TapTarget.minimum)
                // Der Aufruf kann außerhalb des Main Actors kommen.
                PasteButton(payloadType: String.self) { @Sendable [model] texts in
                    let text = texts.joined(separator: "\n")
                    Task { @MainActor in model.paste(text) }
                }
                .tint(AppColor.accentFill)
                .frame(minHeight: TapTarget.minimum)
                rowButton("Rezept lesen", systemImage: "text.viewfinder") {
                    rememberFocus()
                    model.importInput()
                }
                .disabled(!model.canImport)
                // Die Listenzeile sieht deaktiviert sonst genauso aus wie aktiv.
                .opacity(model.canImport ? 1 : 0.4)
            } header: {
                SectionTitle("Link oder Text")
            } footer: {
                Text("Instagram-Links lassen sich nicht laden. Kopiere stattdessen den Text des Beitrags oder wähle einen Screenshot aus.")
                    .foregroundStyle(AppColor.secondaryText)
            }

            Section {
                PhotosPicker(selection: $photo, matching: .images) {
                    RowLabel("Screenshot auswählen", systemImage: "photo")
                }
            } header: {
                SectionTitle("Screenshot")
            } footer: {
                Text("Der Text wird auf deinem Gerät erkannt.")
                    .foregroundStyle(AppColor.secondaryText)
            }

            Section {
                rowButton("Leeres Rezept anlegen", systemImage: "square.and.pencil") {
                    rememberFocus()
                    model.createManually()
                }
            } header: {
                SectionTitle("Selbst eintragen")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task {
            // Mit VoiceOver bleibt der Fokus dort, wohin ihn der Seitenwechsel setzt.
            if model.wasInputFocused, !voiceOverEnabled { isInputFocused = true }
            model.wasInputFocused = false
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            rememberFocus()
            model.start {
                guard let data = try? await item.loadTransferable(type: Data.self) else { throw ImportError.unreadableImage }
                return .image(data)
            }
        }
    }

    /// Schließt die Tastatur sofort, sonst verschiebt sie beim Übergang noch die nächste Seite.
    private func rememberFocus() {
        model.wasInputFocused = isInputFocused
        isInputFocused = false
    }

    private func rowButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { RowLabel(title, systemImage: systemImage) }
    }
}

/// Eigene View statt Methode, weil der Label-Builder von `PhotosPicker` nicht auf dem Main Actor läuft.
private struct RowLabel: View {
    private let title: String
    private let systemImage: String

    nonisolated init(_ title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        Label(title, systemImage: systemImage)
            .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
            .contentShape(Rectangle())
    }
}
