import SwiftUI

private struct OnTaskCanvasKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside a `criaTaskList()` on iOS.
    var onTaskCanvas: Bool {
        get { self[OnTaskCanvasKey.self] }
        set { self[OnTaskCanvasKey.self] = newValue }
    }
}

private struct TaskCanvasRow: ViewModifier {
    @Environment(\.onTaskCanvas) private var onCanvas

    func body(content: Content) -> some View {
        if onCanvas {
            content
                .listRowBackground(Color(.background))
                .listRowSeparator(.hidden)
        } else {
            content
        }
    }
}
