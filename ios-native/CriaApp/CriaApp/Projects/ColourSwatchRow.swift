import CriaKit
import SwiftUI

/// The colours offered for projects and labels (`PROJECT_COLORS` in `sidebarLogic.ts`).
enum SwatchColour {
    static let all = [
        "ef4444", "f97316", "eab308", "22c55e", "06b6d4", "3b82f6", "8b5cf6", "ec4899", "78716c", "000000"
    ]

    /// Spoken names, in the same order as `all`.
    private static let names = ["Red", "Orange", "Yellow", "Green", "Cyan", "Blue", "Purple", "Pink", "Grey", "Black"]

    /// What VoiceOver reads for a swatch, instead of raw hex.
    static func spokenName(_ hex: String?) -> String {
        guard let hex else { return "No colour" }
        return all.firstIndex(of: hex).map { names[$0] } ?? "Custom colour"
    }
}

/// A scrolling row of colour swatches, "no colour" first.
struct ColourSwatchRow: View {
    var colours = SwatchColour.all
    @Binding var selection: String?
    /// Counts swatch taps, for the selection haptic.
    @State private var picks = 0

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Self.spacing) {
                swatch(nil)
                ForEach(colours, id: \.self) { swatch($0) }
            }
        }
        .sensoryFeedback(.selection, trigger: picks)
    }

    /// On iOS each swatch's 44pt tap area already keeps the circles apart.
    private static let spacing: CGFloat? = Theme.touchTarget > 0 ? 0 : nil

    private func swatch(_ hex: String?) -> some View {
        Button {
            selection = hex
            picks += 1
        } label: {
            Circle()
                .fill(Color(hexString: hex) ?? Color(.muted))
                .frame(width: 28, height: 28)
                .overlay(Circle().stroke(Color(.primary), lineWidth: selection == hex ? 3 : 0))
                .overlay { if hex == nil { Image(systemName: "slash.circle").font(Theme.caption) } }
                .criaHitTarget()
        }
        .buttonStyle(.plain)
        .macPointer()
        .accessibilityLabel(SwatchColour.spokenName(hex))
        .accessibilityAddTraits(selection == hex ? .isSelected : [])
    }
}
