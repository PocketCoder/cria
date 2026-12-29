import AppKit
import CriaKit
import SwiftUI

/// Quick add as a panel of its own, laid out as Spotlight is: 640pt wide, centred 190pt from the top of the screen. It
/// opens in front, moves when its background is dragged, and goes behind whatever window is clicked next.
/// ⌘N and the global hotkey open it through `MacActions.addRequest`, and each list's New Task row opens it
/// directly with its day or project: one quick add everywhere. It hosts the shared `QuickAddSheet` in its Mac layout.
/// Esc or adding the task closes it; asking for it while it is open brings it forward with its draft.
@MainActor
final class QuickAddPanel {
    static let shared = QuickAddPanel()
    private var panel: NSPanel?
    /// The account the open panel adds to.
    private var services: AppServices?
    /// The open panel holds the stored draft. One opened with its own text (a link) does not.
    private var holdsDraft = false

    private static let width: CGFloat = 640
    private static let topInset: CGFloat = 190

    func show(
        services: AppServices, contextProjectId: String?, initialLine: String, initialDueDate: Date? = nil,
        screen: QuickAddPanelScreen = .add
    ) {
        // Read before the panel takes key: opened from the app (⌘N), it sits over that window; from another app (the
        // global shortcut), over the screen.
        let anchor = NSApp.keyWindow ?? NSApp.mainWindow
        // The open panel may hold a task half typed. A plain "new task" goes back to it; a request that brings its own
        // text or screen would replace it, so that asks first.
        if let panel, self.services === services {
            refocus()
            guard !initialLine.isEmpty || screen != .add, panel.attachedSheet == nil else { return }
            confirmReplacing(panel) { [weak self] in
                // As the alert says; else it would come back in the next one.
                if self?.holdsDraft == true { QuickAddDraft.clear() }
                self?.close()
                self?.show(
                    services: services, contextProjectId: contextProjectId, initialLine: initialLine,
                    initialDueDate: initialDueDate, screen: screen
                )
            }
            return
        }
        close()
        self.services = services
        holdsDraft = initialLine.isEmpty
        let sheet = QuickAddPanelRoot(
            services: services, contextProjectId: contextProjectId, initialLine: initialLine,
            initialDueDate: initialDueDate, onClose: { [weak self] in self?.close() }, screen: screen
        )
        let root = sheet
            .frame(width: Self.width)
            .fixedSize(horizontal: false, vertical: true)
            // Opaque: a material let the desktop and the window's edge show through as a streak across the panel.
            // It moves the panel: `isMovableByWindowBackground` does not reliably reach through a hosting view. Behind the
            // content, so dragging in a text field still selects text.
            .background {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Color(nsColor: .windowBackgroundColor))
                    .gesture(WindowDragGesture())
                    .allowsWindowActivationEvents(true)
            }
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(Color(.border), lineWidth: 0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .tint(Color(.primary))
            .modifier(MacPreferenceEnvironment())
        let host = NSHostingView(rootView: root)
        host.sizingOptions = [.preferredContentSize]

        let panel = makePanel(host)
        self.panel = panel
        // Fitted before placing, so the top edge lands 190pt down rather than moving when the content sizes itself.
        // The width is fixed: fittingSize can report a narrower width before SwiftUI's first layout, which put the
        // panel's left edge, not its centre, on the window's centre line.
        panel.setContentSize(NSSize(width: Self.width, height: host.fittingSize.height))
        place(panel, over: anchor)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func makePanel(_ content: NSView) -> QuickAddWindow {
        let panel = QuickAddWindow(
            contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 220),
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.onCancel = { [weak self] in self?.close() }
        panel.contentView = content
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        // Not floating: that kept it over every other window while the user was working elsewhere. ⌘N or the global
        // shortcut brings it back with its draft.
        panel.level = .normal
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        return panel
    }

    /// Brings an open panel back to the front, with what it holds. False when none is open.
    @discardableResult
    func refocus() -> Bool {
        guard let panel else { return false }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        return true
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
        services = nil
    }

    /// A sheet on the panel, not a modal loop: requests arrive from SwiftUI update handlers.
    private func confirmReplacing(_ panel: NSPanel, onReplace: @escaping () -> Void) {
        let alert = NSAlert()
        alert.messageText = "Replace what is in quick add?"
        alert.informativeText = "Quick add is already open. Anything typed there and not added is lost."
        alert.addButton(withTitle: "Replace")
        alert.addButton(withTitle: "Cancel")
        alert.beginSheetModal(for: panel) { response in
            if response == .alertFirstButtonReturn { onReplace() }
        }
    }

    /// Centred over the app's window when it was opened from there (120pt below its top), else on the screen with the
    /// mouse, 190pt below the top of the visible area. The hosting view grows the panel downwards as chips come and go.
    private func place(_ panel: NSPanel, over anchor: NSWindow?) {
        if let anchor, anchor.isVisible, anchor !== panel {
            let frame = anchor.frame
            let left = frame.midX - Self.width / 2
            panel.setFrameTopLeftPoint(NSPoint(x: left, y: frame.maxY - 120))
            return
        }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else {
            panel.center()
            return
        }
        let left = visible.midX - Self.width / 2
        panel.setFrameTopLeftPoint(NSPoint(x: left, y: visible.maxY - Self.topInset))
    }
}

/// A borderless panel that can still take typing, and closes on Esc.
private final class QuickAddWindow: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

/// The panel's three screens.
enum QuickAddPanelScreen { case add, ramble, photo }

/// What the panel shows: quick add, or the Ramble or From photo screen it swaps to. Back on either returns to quick
/// add; adding their tasks also returns, so the panel stays the one place new tasks come from.
private struct QuickAddPanelRoot: View {

    let services: AppServices
    let contextProjectId: String?
    let initialLine: String
    let initialDueDate: Date?
    let onClose: () -> Void
    @State var screen: QuickAddPanelScreen

    var body: some View {
        switch screen {
        case .add:
            QuickAddSheet(
                services: services, contextProjectId: contextProjectId, initialLine: initialLine,
                initialDueDate: initialDueDate, onRamble: { screen = .ramble }, onPhoto: { screen = .photo }, onClose: onClose
            )
        case .ramble:
            RambleSheet(services: services, onClose: { screen = .add })
        case .photo:
            ShoppingPhotoSheet(services: services, onClose: { screen = .add })
        }
    }
}
