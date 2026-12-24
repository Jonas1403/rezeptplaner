import Core
import DesignSystem
import SwiftUI

public struct ImportView: View {
    private let pending: PendingImport?

    public init(pending: PendingImport?) {
        self.pending = pending
    }

    public var body: some View {
        EmptyState("Import", systemImage: "square.and.arrow.down", message: pending?.text ?? "Der Import folgt.")
    }
}
