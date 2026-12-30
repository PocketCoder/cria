import CriaKit
import SwiftUI

/// The swatches offered for a task: the project and label editors' set (`PROJECT_COLORS` in `sidebarLogic.ts`).
let taskColours = [
    "ef4444", "f97316", "eab308", "22c55e", "06b6d4", "3b82f6", "8b5cf6", "ec4899", "78716c", "000000"
]

/// Spoken names for the swatches, in the same order, so VoiceOver does not read out raw hex.
let taskColourNames = ["Red", "Orange", "Yellow", "Green", "Cyan", "Blue", "Purple", "Pink", "Grey", "Black"]

/// A filled circle in the colour, as an image a menu will not repaint in its own tint.
func colourSwatch(_ hex: String) -> Image {
    let colour = PlatformColor(Color(hexString: hex) ?? .gray)
    #if os(macOS)
    let image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [colour])) ?? NSImage()
    image.isTemplate = false
    return Image(nsImage: image)
    #else
    let image = UIImage(systemName: "circle.fill")?.withTintColor(colour, renderingMode: .alwaysOriginal) ?? UIImage()
    return Image(uiImage: image)
    #endif
}
