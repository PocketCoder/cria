import CriaKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Design system v2: the widgets wear Cria's own colours (the Fleece canvas, Llama purple, coral for overdue) instead
/// of the system's. The app's `Color(ThemeToken)` is not in this target, so this builds the same light and dark pair.
enum WidgetTheme {
    static func color(_ token: ThemeToken) -> Color {
        let pair = token.pair
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            let rgb = (traits.userInterfaceStyle == .dark ? pair.dark : pair.light).rgb
            return UIColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
        #else
        return Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let rgb = (isDark ? pair.dark : pair.light).rgb
            return NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
        #endif
    }

    static let background = color(.background)
    static let foreground = color(.foreground)
    static let secondary = color(.mutedForeground)
    static let accent = color(.primary)
    static let overdue = color(.destructive)
}
