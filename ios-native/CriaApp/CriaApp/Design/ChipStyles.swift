import CriaKit
import SwiftUI

extension CriaChip {
    /// The due date's chip, the prominent one of a task's dates: red once `iso` is today or past.
    static func due(_ text: String, iso: String, repeats: Bool = false) -> CriaChip {
        let icon = repeats ? "repeat" : TaskSymbol.due
        guard !DueDates.isDeadlinePressing(iso, now: Date()) else {
            return CriaChip(text: text, systemImage: icon, tint: Color(.destructive))
        }
        return CriaChip(text: text, systemImage: icon, tint: Color(.primary), textTint: Color(.foreground))
    }

    /// The start date's chip, muted: it does not decide the day.
    static func start(_ text: String) -> CriaChip {
        CriaChip(text: text, systemImage: TaskSymbol.start, tint: Color(.mutedForeground))
    }
}

/// How big a `CriaChip` draws. Rows keep `.regular`; a chip row that is the main control, such as quick add's on iOS,
/// sets `.large` so its text is readable and its targets are easier to tap.
enum CriaChipSize {
    case regular, large
}

private struct CriaChipSizeKey: EnvironmentKey {
    static let defaultValue = CriaChipSize.regular
}

extension EnvironmentValues {
    var criaChipSize: CriaChipSize {
        get { self[CriaChipSizeKey.self] }
        set { self[CriaChipSizeKey.self] = newValue }
    }
}
