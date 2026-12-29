#if DEBUG
import CriaKit
import SwiftUI

// Previews of the components that need no account or database.

#Preview("Completion rings") {
    VStack(alignment: .leading) {
        ForEach(0..<6, id: \.self) { priority in
            HStack {
                PriorityCheck(priority: priority, isDone: false) { true }
                PriorityCheck(priority: priority, isDone: true) { true }
            }
        }
    }
    .padding()
}

#Preview("Chips") {
    VStack(alignment: .leading) {
        CriaChip(text: "Due tomorrow", systemImage: TaskSymbol.due, tint: Color(.primary), textTint: Color(.foreground))
        CriaChip(text: "Due today", systemImage: TaskSymbol.due, tint: Color(.destructive))
        CriaChip(text: "Errands", dot: Color(.info))
        CriaChip(text: "Selected", tint: Color(.primary), filled: true)
    }
    .padding()
}

#Preview("Month grid") {
    @Previewable @State var selected = Date()
    MonthGrid(selected: $selected, busyDays: [])
        .padding()
}

#Preview("Failure alert") {
    @Previewable @State var failure: String? = "This project is archived, so its tasks cannot be changed."
    Button("Show") { failure = "This project is archived, so its tasks cannot be changed." }
        .padding()
        .failureAlert(message: $failure)
}
#endif
