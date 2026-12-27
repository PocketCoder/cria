import CriaKit
import Observation
import SwiftUI

/// Half-typed comments by task (local id), so closing a card, the details or the app does not lose one: it is there
/// when the task is opened again. Never sent by itself.
@MainActor @Observable
final class CommentDrafts {
    static let shared = CommentDrafts()
    private var texts = CommentDraftStore.load()

    subscript(taskLocalId: String) -> String {
        get { texts[taskLocalId] ?? "" }
        set {
            texts[taskLocalId] = newValue.isEmpty ? nil : newValue
            CommentDraftStore.save(texts)
        }
    }

    func binding(for taskLocalId: String) -> Binding<String> {
        Binding(get: { self[taskLocalId] }, set: { self[taskLocalId] = $0 })
    }

    /// Call after the account's stored values were deleted, or the copy in memory would write them back.
    func reload() {
        texts = CommentDraftStore.load()
    }
}
