import SwiftUI

/// Zutat mit fertig formatierter Menge. Mit `isChecked` wird die ganze Zeile zum Abhaken antippbar.
public struct IngredientRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let name: String
    private let amount: String?
    private let detail: String?
    private let isChecked: Binding<Bool>?

    public init(name: String, amount: String? = nil) {
        self.name = name
        self.amount = amount
        self.detail = nil
        self.isChecked = nil
    }

    /// - Parameter detail: Zweite Zeile unter dem Namen, z. B. die Rezepte, für die die Zutat gebraucht wird.
    public init(name: String, amount: String? = nil, detail: String? = nil, isChecked: Binding<Bool>) {
        self.name = name
        self.amount = amount
        self.detail = detail
        self.isChecked = isChecked
    }

    public var body: some View {
        if let isChecked {
            Button {
                isChecked.wrappedValue.toggle()
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.medium) {
                    Image(systemName: isChecked.wrappedValue ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isChecked.wrappedValue ? AppColor.success : AppColor.secondaryText)
                        .contentTransition(.symbolEffect(.replace))
                    VStack(alignment: .leading, spacing: 0) {
                        content(checked: isChecked.wrappedValue)
                        if let detail {
                            Text(detail)
                                .font(.footnote)
                                .foregroundStyle(AppColor.secondaryText)
                                .multilineTextAlignment(.leading)
                        }
                    }
                }
                .contentShape(Rectangle())
                .animation(reduceMotion ? nil : Motion.quick, value: isChecked.wrappedValue)
            }
            .buttonStyle(.plain)
            .accessibilityLabel([spokenText, detail].compactMap { $0 }.joined(separator: ", "))
            .accessibilityValue(isChecked.wrappedValue ? "Abgehakt" : "Offen")
        } else {
            content(checked: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spokenText)
        }
    }

    private func content(checked: Bool) -> some View {
        layout {
            Text(name)
                .strikethrough(checked)
                .foregroundStyle(checked ? AppColor.secondaryText : Color.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let amount {
                Text(amount)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.secondaryText)
                    .rollingNumber(trigger: amount)
            }
        }
        .font(AppFont.body)
        .multilineTextAlignment(.leading)
        .frame(minHeight: TapTarget.minimum)
        .contentShape(Rectangle())
    }

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xSmall))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.medium))
    }

    private var spokenText: String {
        [amount, name].compactMap { $0 }.joined(separator: " ")
    }
}

#Preview {
    @Previewable @State var isChecked = true
    List {
        IngredientRow(name: "Rote Linsen", amount: "250 g")
        IngredientRow(name: "Salz")
        IngredientRow(name: "Zitronen", amount: "2 Stk.", detail: "Linsensuppe", isChecked: $isChecked)
    }
}
