import Observation
import SwiftUI

/// Half-typed comments by task (local id), so closing a card or the details does not lose one: it is there when the
/// task is opened again. Kept in memory only, and never sent by itself.
@MainActor @Observable
final class CommentDrafts {
    static let shared = CommentDrafts()
    private var texts: [String: String] = [:]

    subscript(taskLocalId: String) -> String {
        get { texts[taskLocalId] ?? "" }
        set { texts[taskLocalId] = newValue.isEmpty ? nil : newValue }
    }

    func binding(for taskLocalId: String) -> Binding<String> {
        Binding(get: { self[taskLocalId] }, set: { self[taskLocalId] = $0 })
    }
}
