import SwiftUI

/// The symbols for a task's fields, one meaning each: the star is only a favourite and the flag only a deadline.
enum TaskSymbol {
    /// The due date, the one that decides the day a task falls under.
    static let due = "calendar"
    static let start = "arrow.right.circle"
    static let priority = "exclamationmark"
}

extension View {
    /// The capsule behind a toast floating over content: Liquid Glass on iOS and macOS 26, a material before.
    func floatingGlass() -> some View {
        modifier(FloatingGlass())
    }

    /// Widens what a tap hits without moving anything: the content keeps its size and place in the layout. Touch only;
    /// on the Mac the tap area is the content's own rectangle. Goes on a button's label.
    func touchExpanded(horizontal: CGFloat = 0, vertical: CGFloat = 0) -> some View {
        #if os(iOS)
        padding(.horizontal, horizontal)
            .padding(.vertical, vertical)
            .contentShape(Rectangle())
            .padding(.horizontal, -horizontal)
            .padding(.vertical, -vertical)
        #else
        contentShape(Rectangle())
        #endif
    }
}

private struct FloatingGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            content.glassEffect(.regular, in: Capsule())
        } else {
            #if os(macOS)
            content
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color(.border), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
            #else
            content
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
            #endif
        }
    }
}
