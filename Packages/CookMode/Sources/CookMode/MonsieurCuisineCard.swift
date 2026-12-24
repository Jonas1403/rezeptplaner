import Core
import DesignSystem
import Foundation
import SwiftUI

/// Aufklappbare Hinweise für den Monsieur Cuisine zu einem Schritt.
struct MonsieurCuisineCard: View {
    private struct Row: Identifiable {
        let name: String
        let value: String
        var id: String { name }
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let advice: ThermoAdvice
    /// Standardmäßig eingeklappt. `-expandMonsieurCuisine YES` klappt die Karte für CI-Screenshots auf.
    @State private var isExpanded = UserDefaults.standard.bool(forKey: "expandMonsieurCuisine")

    init(step: RecipeStep) {
        advice = ThermoAdvisor.advice(for: step)
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: Spacing.large) {
                Text(advice.suitability.reason)
                if !advice.recipeProblems.isEmpty {
                    textList("Einstellung im Rezept passt nicht", advice.recipeProblems)
                }
                if let suggestion = advice.suggestion {
                    settings(suggestion)
                    if !suggestion.openPoints.isEmpty {
                        textList("Nicht belegt, bitte selbst wählen", suggestion.openPoints)
                    }
                    if !suggestion.notes.isEmpty {
                        textList("Hinweise", suggestion.notes)
                    }
                }
                Text("Die App steuert das Gerät nicht, stelle alles von Hand ein. Die Modelle unterscheiden sich. Hier gilt die vorsichtigste Grenze der verglichenen Anleitungen, maßgeblich ist die Anleitung deines Geräts.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let sources = advice.suggestion?.sources, !sources.isEmpty {
                    sourceLinks(sources)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, Spacing.medium)
        } label: {
            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text("Monsieur Cuisine")
                    .font(.subheadline.weight(.semibold))
                Label(verdictText, systemImage: verdictSymbol)
                    .font(.subheadline)
                    // `.secondary` wäre im Label der DisclosureGroup eine blasse Akzentfarbe.
                    .foregroundStyle(Color.primary)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .padding(Spacing.large)
        .background(AppColor.surface, in: .rect(cornerRadius: Radius.card))
    }

    private func settings(_ suggestion: ThermoSuggestion) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            heading(suggestion.origin == .recipe ? "Einstellung aus dem Rezept" : "Vorschlag nach Herstellerangaben")
            ForEach(rows(for: suggestion)) { row in
                rowLayout {
                    Text(row.name)
                    if !dynamicTypeSize.isAccessibilitySize {
                        Spacer(minLength: 0)
                    }
                    Text(row.value)
                        .fontWeight(.semibold)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xSmall))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.medium))
    }

    private func rows(for suggestion: ThermoSuggestion) -> [Row] {
        var rows: [Row] = []
        if let program = suggestion.program { rows.append(Row(name: "Programm", value: program)) }
        if let temperature = suggestion.temperatureCelsius {
            rows.append(Row(name: "Temperatur", value: temperature == 0 ? "aus" : "\(temperature) °C"))
        }
        if let speed = suggestion.speed { rows.append(Row(name: "Stufe", value: "\(speed)")) }
        if let seconds = suggestion.seconds { rows.append(Row(name: "Dauer", value: DurationText.spoken(seconds: seconds))) }
        if let reverse = suggestion.reverse { rows.append(Row(name: "Drehrichtung", value: reverse ? "Linkslauf" : "Rechtslauf")) }
        if let attachment = suggestion.attachment { rows.append(Row(name: "Zubehör", value: attachment)) }
        return rows
    }

    private func textList(_ title: String, _ lines: [String]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            heading(title)
            ForEach(lines, id: \.self) { line in
                Text(line)
            }
        }
        .font(.subheadline)
    }

    private func sourceLinks(_ sources: [ManualSource]) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(sources, id: \.self) { source in
                    if let url = URL(string: source.url) {
                        Link(destination: url) {
                            tappable(Text("\(source.model), Seite \(source.page)"))
                        }
                    }
                }
            }
        } label: {
            tappable(Text("Quellen: Anleitungen des Herstellers"))
        }
        .font(.footnote)
    }

    /// Muss ins Label: Ein Rahmen um Button oder Link vergrößert die Trefferfläche nicht.
    private func tappable(_ text: Text) -> some View {
        text
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: TapTarget.minimum, alignment: .leading)
            .contentShape(Rectangle())
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
    }

    private var verdictText: String {
        switch advice.suitability.verdict {
        case .suitable: "Geeignet"
        case .unsuitable: "Nicht geeignet"
        case .unclear: "Nicht eindeutig"
        }
    }

    private var verdictSymbol: String {
        switch advice.suitability.verdict {
        case .suitable: "checkmark.circle"
        case .unsuitable: "xmark.circle"
        case .unclear: "questionmark.circle"
        }
    }
}
