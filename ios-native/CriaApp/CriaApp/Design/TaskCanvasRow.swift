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

/// A task's row on the iOS canvas. Left alone, a plain list adds about 15pt above and below every row, on top of the
/// ring's 44pt target, so the insets are set: none for a row, and a gap around the open card.
struct TaskRowInsets: ViewModifier {
    let isOpenCard: Bool
    @Environment(\.onTaskCanvas) private var onCanvas

    func body(content: Content) -> some View {
        #if os(iOS)
        let gap: CGFloat = isOpenCard ? 8 : 0
        let side: CGFloat = isOpenCard ? Theme.rowMargin : 0
        content.listRowInsets(onCanvas ? EdgeInsets(top: gap, leading: side, bottom: gap, trailing: side) : nil)
        #else
        content
        #endif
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
