import CriaKit
import SwiftUI

/// Values a view reads from the store the first time it needs them and keeps while it is on screen, so evaluating
/// `body` again does not repeat the query. Hold it in `@State`. Not observable: filling it must not redraw the view.
/// For what should follow later changes, use `LiveValue`.
@MainActor
final class ReadOnce<Key: Hashable, Value> {
    private var values: [Key: Value] = [:]

    func value(for key: Key, read: () -> Value) -> Value {
        if let known = values[key] { return known }
        let fresh = read()
        values[key] = fresh
        return fresh
    }
}

/// One label's tasks, titled with the label's name.
struct LabelTasksScreen: View {
    let services: AppServices
    let labelLocalId: String
    @State private var titles = ReadOnce<String, String>()

    var body: some View {
        let title = titles.value(for: labelLocalId) {
            (try? services.store.labels())?.first { $0.localId == labelLocalId }?.title ?? "Label"
        }
        TaskListView(services: services, source: .label(labelLocalId), title: title)
    }
}
