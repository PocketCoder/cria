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

struct TaskCanvasRow: ViewModifier {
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

extension View {
    /// `criaSurface()` on the task canvas: grouped cells on `Color(.background)`, for project views (Table) that sit
    /// beside the List, Board and Gantt views, so switching views keeps one page colour.
    func criaCanvasSurface() -> some View {
        #if os(macOS)
        criaSurface()
        #else
        scrollContentBackground(.hidden)
            .background(Color(.background))
        #endif
    }
}
