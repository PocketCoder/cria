import CriaKit
import SwiftUI

/// Which date the date sheet is editing.
enum TaskDateField: String, Identifiable {
    case due, start, end
    var id: String { rawValue }

    var title: String {
        switch self {
        case .due: return "Due date"
        case .start: return "Start date"
        case .end: return "End date"
        }
    }
}
