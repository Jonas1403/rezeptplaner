import SwiftUI

/// Zutat mit fertig formatierter Menge. Mit `isChecked` wird die ganze Zeile zum Abhaken antippbar.
public struct IngredientRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let name: String
    private let amount: String?
    private let isChecked: Binding<Bool>?

    public init(name: String, amount: String? = nil) {
        self.name = name
        self.amount = amount
        self.isChecked = nil
    }

    public init(name: String, amount: String? = nil, isChecked: Binding<Bool>) {
        self.name = name
        self.amount = amount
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
                        .foregroundStyle(isChecked.wrappedValue ? AppColor.success : Color.secondary)
                    content(checked: isChecked.wrappedValue)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(spokenText)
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
                .foregroundStyle(checked ? .secondary : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let amount {
                Text(amount)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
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
        IngredientRow(name: "Zitronen", amount: "2 Stk.", isChecked: $isChecked)
    }
}
