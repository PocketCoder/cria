import AppKit
import CriaKit
import KeyboardShortcuts
import SwiftUI

/// The Mac-only preferences, stored in `UserDefaults`. Defaults follow the Tauri app's `trayIconEnabled` (on),
/// `closeToTray` (on) and `hideDockOnTray` (off).
enum MacPrefs {
    static let menuBar = "cria.mac.menuBarExtra"
    static let closeToMenuBar = "cria.mac.closeToMenuBar"
    static let hideDock = "cria.mac.hideDockIcon"
    /// Settings > Customise > Show favourite projects (read by `MacSidebar`).
    static let showFavourites = "cria.mac.showFavouriteProjects"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            menuBar: true, closeToMenuBar: true, hideDock: false, showFavourites: true
        ])
    }
}

extension KeyboardShortcuts.Name {
    /// The design's global shortcut: ⌥Space.
    static let quickAdd = Self("quickAdd", initial: .init(.space, modifiers: [.option]))
}

extension Notification.Name {
    /// Asks the open window to show quick add (the global hotkey and the menu bar).
    static let criaQuickAdd = Notification.Name("io.cria.mac.quickAdd")
}

/// The reminder and summary schedulers and the Spotlight and widget refresh. They belong to the signed-in session, not
/// to the window: with the window closed to the menu bar, a pull that changes a reminder must still reschedule it.
@MainActor
final class MacBackground {
    static let shared = MacBackground()
    private var running: ObjectIdentifier?
    private var tasks: [Task<Void, Never>] = []

    func start(_ services: AppServices) {
        guard running != ObjectIdentifier(services) else { return }
        stop()
        running = ObjectIdentifier(services)
        let store = services.store
        tasks = [
            Task { await SyncSideEffects.run(services: services) },
            Task { await ReminderScheduler.run(store: store) },
            Task { await SummaryScheduler.run(store: store) },
            Task { await AppIconBadge.run(store: store) }
        ]
    }

    func stop() {
        // An open quick add would add to the account that signed out. Not on the first start, which a cria://add link
        // may have opened it for.
        if running != nil { QuickAddPanel.shared.close() }
        tasks.forEach { $0.cancel() }
        tasks = []
        running = nil
        AppIconBadge.show(0)
    }
}

/// Finding and raising the main window. With no window (closed to the menu bar) it opens a `cria://` link, which makes
/// the WindowGroup create one and hands the link to its shell: no private AppKit selector, and exactly one window.
@MainActor
enum MacWindows {
    /// The main window, not the Settings window or a panel such as the menu bar popover.
    private static var mainWindow: NSWindow? {
        let candidates = NSApp.windows.filter { window in
            guard window.canBecomeMain, !(window is NSPanel) else { return false }
            return !(window.identifier?.rawValue.localizedCaseInsensitiveContains("settings") ?? false)
        }
        return candidates.first { $0.isVisible && !$0.isMiniaturized } ?? candidates.first { $0.isMiniaturized }
    }

    /// Brings the main window forward, or opens `link` (which creates a window) when there is none.
    static func showMain(opening link: String = "cria://today") {
        NSApp.activate(ignoringOtherApps: true)
        if let window = mainWindow {
            window.makeKeyAndOrderFront(nil)
        } else if let url = URL(string: link) {
            // To this app by path: stable and nightly both claim cria://, and macOS may pick the other one.
            NSWorkspace.shared.open(
                [url], withApplicationAt: Bundle.main.bundleURL, configuration: NSWorkspace.OpenConfiguration()
            )
        }
    }

    static func requestQuickAdd() {
        // Already open, perhaps behind another app: back to it, with what was typed.
        if QuickAddPanel.shared.refocus() { return }
        if mainWindow != nil {
            // The shell opens the floating quick-add panel, which activates the app itself; the window stays put.
            NotificationCenter.default.post(name: .criaQuickAdd, object: nil)
        } else {
            // A new window shows quick add for this link, as for any cria://add link.
            showMain(opening: "cria://add")
        }
    }
}

/// Close to the menu bar, hiding the Dock icon while no window is open, and the global quick-add hotkey.
@MainActor
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MacPrefs.registerDefaults()
        KeyboardShortcuts.onKeyUp(for: .quickAdd) {
            Task { @MainActor in MacWindows.requestQuickAdd() }
        }
        let center = NotificationCenter.default
        center.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { [weak self] _ in
            // After the window has gone, not while it is closing.
            Task { @MainActor in self?.updateActivationPolicy() }
        }
        center.addObserver(forName: NSWindow.didBecomeMainNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.updateActivationPolicy() }
        }
    }

    /// Keeps running in the menu bar when the last window closes, unless Settings says to quit.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !UserDefaults.standard.bool(forKey: MacPrefs.closeToMenuBar)
    }

    /// ⌘Q and a Sparkle relaunch destroy no view, so nothing typed would be saved. Ending the edit in every window makes
    /// each editor save as it does when it loses the keyboard. Notes save at once; a SwiftUI field learns of the lost
    /// focus on its next update, so quitting waits a moment for it.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let editing = sender.windows.filter { $0.firstResponder is NSText }
        guard !editing.isEmpty else { return .terminateNow }
        for window in editing { window.makeFirstResponder(nil) }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    private func updateActivationPolicy() {
        MacActivation.update()
    }
}

/// Dock icon visibility: hidden while no window is open when "Hide the Dock icon" is on.
@MainActor
enum MacActivation {
    static func update() {
        let hide = UserDefaults.standard.bool(forKey: MacPrefs.hideDock)
        let hasWindow = NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
        let wanted: NSApplication.ActivationPolicy = hide && !hasWindow ? .accessory : .regular
        if NSApp.activationPolicy() != wanted { NSApp.setActivationPolicy(wanted) }
    }
}
