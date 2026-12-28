import CriaKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

extension Color {
    /// A colour that follows the system light or dark appearance, from a ported `globals.css` token.
    init(_ token: ThemeToken) {
        self = Self.themed(token)
    }

    /// One `Color` per token: building a dynamic colour for every use, in every row of every render, was a visible
    /// share of the main thread's time.
    private nonisolated(unsafe) static var themedColours: [ThemeToken: Color] = [:]
    private static let themedLock = NSLock()

    private static func themed(_ token: ThemeToken) -> Color {
        themedLock.lock()
        defer { themedLock.unlock() }
        if let cached = themedColours[token] { return cached }
        let colour = makeThemed(token)
        themedColours[token] = colour
        return colour
    }

    private static func makeThemed(_ token: ThemeToken) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            let rgb = token.spec(
                isDark: traits.userInterfaceStyle == .dark, highContrast: traits.accessibilityContrast == .high
            ).rgb
            return UIColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
        #else
        return Color(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [
                .aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua
            ])
            let rgb = token.spec(
                isDark: match == .darkAqua || match == .accessibilityHighContrastDarkAqua,
                highContrast: match == .accessibilityHighContrastAqua || match == .accessibilityHighContrastDarkAqua
            ).rgb
            return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
        #endif
    }

    /// Parses a Vikunja hex colour (with or without `#`). Nil when it is not six hex digits.
    init?(hexString: String?) {
        guard let raw = hexString?.trimmingCharacters(in: CharacterSet(charactersIn: "# ")),
              raw.count == 6, let value = UInt32(raw, radix: 16) else { return nil }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

/// Native type: SF Pro through Dynamic Type text styles everywhere. Onest is used only for navigation large
/// titles (see `applyNavigationAppearance()`) and the login wordmark.
enum Theme {
    static let brandFont = "Onest-Bold"

    /// The page behind task lists, boards and the timeline: the Mac window's own colour there, so a board or Gantt
    /// chart doesn't sit on a second dark beside the sidebar and header.
    static var canvas: Color {
        #if os(macOS)
        MacTheme.window
        #else
        Color(.background)
        #endif
    }

    /// Sideways scrollers (board columns, undated Gantt chips): hidden on iOS, the system's own on the Mac.
    static var horizontalScrollIndicators: ScrollIndicatorVisibility {
        #if os(macOS)
        .automatic
        #else
        .hidden
        #endif
    }

    static let rowTitle = Font.body
    static let rowSubtitle = Font.subheadline
    static let headline = Font.headline
    static let title = Font.title2.weight(.semibold)
    static let chip = Font.caption.weight(.medium)
    /// Chips that are the main control (quick add's row on iOS).
    static let largeChip = Font.subheadline.weight(.medium)
    static let caption = Font.footnote
    /// Design system v2: 12pt is the floor, so the smallest tier is caption (12pt), not caption2 (11pt).
    static let footnote = Font.caption
    static let wordmark = Font.custom(brandFont, size: 34, relativeTo: .largeTitle)
    #if os(macOS)
    /// Ramble's transcript and proposal titles. The Mac quick-add panel keeps its fixed sizes (no Dynamic Type there).
    static let rambleText = Font.system(size: 17)
    static let rambleTitle = Font.system(size: 16)
    #else
    /// Ramble's transcript and proposal titles: text styles, so they follow Dynamic Type.
    static let rambleText = Font.body
    static let rambleTitle = Font.callout
    #endif

    /// Design system v2 has three radii: controls, cards and full (`Capsule`/`Circle`). Controls are buttons, inputs,
    /// menus, list and nav rows, picker rows, segmented tracks and Kanban cards.
    static let controlRadius: CGFloat = 8
    /// Cards and sheets: an opened task, Kanban columns, popovers, panels, dialogs. 22 on iOS, concentric with the
    /// device corners on iOS 26; 14 on the Mac. Inset-grouped sections are drawn by the system.
    #if os(macOS)
    static let cardRadius: CGFloat = 14
    #else
    static let cardRadius: CGFloat = 22
    #endif
    /// Custom cards that sit inside a screen (the project banner, the wide table): the card radius.
    static let radius: CGFloat = cardRadius
    static let chipHeight: CGFloat = 22
    static let largeChipHeight: CGFloat = 32
    #if os(macOS)
    /// The web's 18px check in a pointer-sized target; touch keeps the larger ring and the 44pt target.
    static let checkSize: CGFloat = 18
    /// The least a tappable control may measure; the pointer needs no minimum.
    static let touchTarget: CGFloat = 0
    static let checkTarget: CGFloat = 24
    /// Space between a task row's ring and its title; the 44pt touch target already leaves a margin on iOS.
    static let checkGap: CGFloat = 8
    /// Round icon buttons (quick add's several-tasks): pointer-sized.
    static let roundButton: CGFloat = 30
    /// Where a Kanban card's ring sits: in from the card's edge, and down so it centres on the title's first line.
    static let cardRingInset: CGFloat = 10
    static let cardRingTop: CGFloat = 7
    #else
    static let checkSize: CGFloat = 24
    /// The least a tappable control may measure (Apple's 44pt).
    static let touchTarget: CGFloat = 44
    static let checkTarget: CGFloat = 44
    static let checkGap: CGFloat = 0
    /// A subtask's ring, a little smaller than its parent's; the tap area stays the full 44pt.
    static let subtaskCheckSize: CGFloat = 20
    /// Either side of a task row on the canvas. The ring's target adds 10 more, so the ring lines up with the headings.
    static let rowMargin: CGFloat = 6
    static let cardRingInset: CGFloat = 0
    static let cardRingTop: CGFloat = 0
    #endif

    /// Onest Bold for large titles; inline titles stay SF Pro semibold. Does nothing until `Onest-Bold.ttf` is
    /// bundled and listed under `UIAppFonts`, so the system font stands in.
    @MainActor
    static func applyNavigationAppearance() {
        #if canImport(UIKit)
        guard let onest = UIFont(name: brandFont, size: 34) else { return }
        let scaled = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: onest)
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: scaled, .kern: -0.6]
        #endif
    }
}
