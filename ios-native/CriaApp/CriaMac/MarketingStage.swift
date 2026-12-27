#if DEBUG
import AppKit

/// Sets the Mac up for a marketing screenshot: no Dock or menu bar, a plain backdrop over the desktop, and the window
/// centred in the top-left 1440 by 900 points of the screen, which is what the script photographs.
@MainActor
enum MarketingStage {
    private static let stage = NSSize(width: 1440, height: 900)
    private static let window = NSSize(width: 1240, height: 780)
    private static var backdrop: NSWindow?

    static func prepare() {
        // A window restored from an earlier scene would be a second one.
        UserDefaults.standard.set(true, forKey: "ApplePersistenceIgnoreState")
    }

    static func arrange(isDark: Bool) async {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.presentationOptions = [.hideDock, .hideMenuBar]
        guard let screen = NSScreen.screens.first,
              let main = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }) else { return }
        let area = NSRect(
            x: screen.frame.minX, y: screen.frame.maxY - stage.height, width: stage.width, height: stage.height
        )
        showBackdrop(over: screen.frame, isDark: isDark)
        main.setFrame(
            NSRect(x: area.midX - window.width / 2, y: area.midY - window.height / 2, width: window.width, height: window.height),
            display: true
        )
        main.makeKeyAndOrderFront(nil)
        try? await Task.sleep(for: .seconds(1))
    }

    private static func showBackdrop(over frame: NSRect, isDark: Bool) {
        let cover = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        let view = NSView(frame: NSRect(origin: .zero, size: frame.size))
        let layer = CAGradientLayer()
        let shades: [NSColor] = isDark
            ? [NSColor(srgbRed: 0.11, green: 0.09, blue: 0.18, alpha: 1), NSColor(srgbRed: 0.25, green: 0.18, blue: 0.38, alpha: 1)]
            : [NSColor(srgbRed: 0.80, green: 0.74, blue: 0.93, alpha: 1), NSColor(srgbRed: 0.95, green: 0.92, blue: 0.99, alpha: 1)]
        layer.colors = shades.map(\.cgColor)
        view.layer = layer
        view.wantsLayer = true
        cover.contentView = view
        cover.isReleasedWhenClosed = false
        cover.ignoresMouseEvents = true
        cover.orderFront(nil)
        backdrop = cover
    }
}
#endif
