import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The reading face (design system v2): Newsreader for what people write at length, such as task descriptions,
/// project descriptions and comments. Everything that is interface stays SF Pro (and Onest for the wordmark). It
/// scales with Dynamic Type on iOS. When the font is not bundled, the system body font stands in.
enum ReadingType {
    /// iOS: the body text style's 17pt, scaled. Mac: 15pt, a little above the 13pt system body, as notes are read.
    #if os(macOS)
    static let baseSize: CGFloat = 15
    #else
    static let baseSize: CGFloat = 17
    #endif
    /// Space between lines, as a multiple of the font's own line height: about 1.5 in CSS terms.
    static let lineHeightMultiple: CGFloat = 1.18

    private static let regular = "Newsreader-Regular"
    private static let italic = "Newsreader-Italic"
    private static let semibold = "Newsreader-SemiBold"

    /// Newsreader has no bold italic in the bundle: bold wins, as a missing slant reads better than a missing weight.
    private static func name(bold: Bool, italic isItalic: Bool) -> String {
        if bold { return semibold }
        return isItalic ? italic : regular
    }

    #if canImport(UIKit)
    static func font(bold: Bool = false, italic: Bool = false) -> UIFont? {
        guard let face = UIFont(name: name(bold: bold, italic: italic), size: baseSize) else { return nil }
        return UIFontMetrics(forTextStyle: .body).scaledFont(for: face)
    }
    #else
    static func font(bold: Bool = false, italic: Bool = false) -> NSFont? {
        NSFont(name: name(bold: bold, italic: italic), size: baseSize)
    }
    #endif

    /// For SwiftUI text that is read rather than scanned (a project's plain description, a note preview).
    static var body: Font {
        Font.custom(regular, size: baseSize, relativeTo: .body)
    }
}
