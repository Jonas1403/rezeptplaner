import SwiftUI

public struct ServingsStepper: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding private var servings: Int
    private let range: ClosedRange<Int>

    public init(servings: Binding<Int>, in range: ClosedRange<Int> = 1...20) {
        self._servings = servings
        self.range = range
    }

    public var body: some View {
        layout {
            Text(valueText)
                .font(AppFont.body)
                .monospacedDigit()
                .modifier(RollingNumber(trigger: servings, contentTransition: .numericText(value: Double(servings))))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            Stepper("Portionen", value: $servings, in: range)
                .labelsHidden()
                .accessibilityValue(valueText)
        }
        .frame(minHeight: TapTarget.minimum)
    }

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.small))
            : AnyLayout(HStackLayout(spacing: Spacing.medium))
    }

    private var valueText: String {
        servings == 1 ? "1 Portion" : "\(servings) Portionen"
    }
}

#Preview {
    @Previewable @State var servings = 4
    Form {
        ServingsStepper(servings: $servings)
    }
}
