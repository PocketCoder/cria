import SwiftUI
#if os(macOS)
import AppKit
#endif

/// Runs `save` when the view goes away, when the app stops being in front (iOS suspends the database right after),
/// and when the Mac app quits. `save` can run several times, so it must do nothing when there is nothing to save.
/// A modifier of its own, so a change of scene phase does not redraw the view it sits on.
struct SaveBeforeLeaving: ViewModifier {
    let save: () -> Void
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { save() }
            }
            #if os(macOS)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in save() }
            #endif
            .onDisappear { save() }
    }
}
