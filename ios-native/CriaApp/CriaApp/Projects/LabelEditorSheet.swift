import CriaKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// A label opened in the editor.
struct LabelEditTarget: Identifiable {
    let label: LabelRecord
    var id: String { label.localId }
}

/// Creates a label, or renames and recolours one. A colour set elsewhere (Vikunja-web allows any) is offered as an extra swatch, so
/// saving keeps it; the colour picker sets any other.
struct LabelEditorSheet: View {
    let services: AppServices
    /// Nil for a new label.
    let label: LabelRecord?
    var onSaved: (LabelRecord) -> Void = { _ in }
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var colour: String?
    @State private var errorMessage: String?

    /// The stored colour as six lowercase digits, so it matches a swatch whatever case or `#` it came with.
    private static func normalised(_ hex: String?) -> String? {
        guard let raw = hex?.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).lowercased(), !raw.isEmpty
        else { return nil }
        return raw
    }

    /// The fixed swatches, then the label's stored colour and the picked one when they are not among them.
    private var swatches: [String] {
        var all = SwatchColour.all
        for extra in [Self.normalised(label?.hexColor), colour].compactMap({ $0 }) where !all.contains(extra) {
            all.append(extra)
        }
        return all
    }

    private var customColour: Binding<Color> {
        Binding(
            get: { Color(hexString: colour) ?? Color(.mutedForeground) },
            set: { colour = Self.hex($0) ?? colour }
        )
    }

    var body: some View { sheetContent.macSheetFrame() }

    @ViewBuilder private var sheetContent: some View {
        NavigationStack {
            Form {
                Section {
                    CriaTextField("Title", text: $title)
                }
                Section("Colour") {
                    ColourSwatchRow(colours: swatches, selection: $colour)
                    ColorPicker("Custom colour", selection: customColour, supportsOpacity: false)
                }
                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(Color(.destructive)) }
                }
            }
                .criaSurface()
            .navigationTitle(label == nil ? "New label" : "Edit label")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(label == nil ? "Add" : "Save", action: save)
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                title = label?.title ?? ""
                colour = Self.normalised(label?.hexColor)
            }
        }
    }

    /// Six lowercase hex digits for a picked colour, clamped to sRGB.
    private static func hex(_ color: Color) -> String? {
        guard let rgb = color.srgbComponents() else { return nil }
        let byte = { (value: CGFloat) in Int((min(max(value, 0), 1) * 255).rounded()) }
        return String(format: "%02x%02x%02x", byte(rgb.red), byte(rgb.green), byte(rgb.blue))
    }

    private func save() {
        do {
            let saved = if let label {
                try services.store.updateLabel(localId: label.localId, title: title, hexColor: colour)
            } else {
                try services.store.createLabel(title: title.trimmingCharacters(in: .whitespacesAndNewlines), hexColor: colour)
            }
            onSaved(saved)
            dismiss()
        } catch LabelEditError.emptyTitle {
            errorMessage = "A label needs a title."
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
