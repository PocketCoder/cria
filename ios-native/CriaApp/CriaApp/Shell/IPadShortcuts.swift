#if os(iOS)
import CriaKit
import SwiftUI

/// Hardware-keyboard shortcuts for the iPad shell, as on the Mac: ⌘K opens the command palette, ⌘N a new task, ⌘F
/// Search, ⌘1 to ⌘9 the tab bar's tabs in order (Settings > Customise > Navigation). The iPhone gets none of them. The buttons are invisible and carry
/// the key equivalents, which also lists them in the overlay iPadOS shows when ⌘ is held.
struct IPadShortcuts: ViewModifier {
    /// The tab bar's tabs, in order; the first nine get ⌘1 to ⌘9.
    let tabs: [AppTab]
    let onPalette: () -> Void
    let onNewTask: () -> Void
    let onGo: (AppTab) -> Void

    func body(content: Content) -> some View {
        if UIDevice.current.userInterfaceIdiom == .pad {
            content.background { keys }
        } else {
            content
        }
    }

    private var keys: some View {
        Group {
            Button("Command Palette", action: onPalette).keyboardShortcut("k", modifiers: .command)
            Button("New Task", action: onNewTask).keyboardShortcut("n", modifiers: .command)
            Button("Search") { onGo(.search) }.keyboardShortcut("f", modifiers: .command)
            ForEach(Array(tabs.prefix(9).enumerated()), id: \.element) { index, tab in
                Button(tab.title) { onGo(tab) }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
            }
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
#endif
