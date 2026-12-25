import SwiftUI

public enum StepProminence: Sendable {
    /// Für die Schrittliste in der Detailansicht.
    case regular
    /// Große Schrift für den Kochmodus.
    case cooking
}

/// Ein Zubereitungsschritt, darunter optionale Zusatzinhalte wie Timer oder Geräteeinstellungen.
public struct StepView<Accessory: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let number: Int
    private let total: Int?
    private let text: String
    private let prominence: StepProminence
    private let accessory: Accessory

    public init(
        number: Int,
        total: Int? = nil,
        text: String,
        prominence: StepProminence = .regular,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.number = number
        self.total = total
        self.text = text
        self.prominence = prominence
        self.accessory = accessory()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            instruction
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(heading). \(text)")
            accessory
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var instruction: some View {
        if prominence == .cooking || dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text(heading)
                    .font(.headline)
                    .foregroundStyle(AppColor.secondaryText)
                Text(text)
                    .font(prominence == .cooking ? AppFont.cookingStep : AppFont.body)
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.medium) {
                Text("\(number).")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.secondaryText)
                Text(text)
                    .font(AppFont.body)
            }
        }
    }

    private var heading: String {
        if let total { "Schritt \(number) von \(total)" } else { "Schritt \(number)" }
    }
}

extension StepView where Accessory == EmptyView {
    public init(number: Int, total: Int? = nil, text: String, prominence: StepProminence = .regular) {
        self.init(number: number, total: total, text: text, prominence: prominence) { EmptyView() }
    }
}

#Preview {
    ScrollView {
        VStack(alignment: .leading, spacing: Spacing.xLarge) {
            StepView(number: 1, text: "Zwiebel würfeln und in Öl glasig dünsten.")
            StepView(number: 2, total: 5, text: "Linsen und Brühe zugeben und köcheln lassen.", prominence: .cooking) {
                Label("20 Minuten", systemImage: "timer")
            }
        }
        .padding(Spacing.large)
    }
}
