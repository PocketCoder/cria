import CriaKit
import SwiftUI

/// The open card's files and comments: how many there are (each opens All details), and a one-line field that adds a
/// comment without leaving the list.
struct InlineActivityRow: View {
    let services: AppServices
    let taskLocalId: String
    let onAllDetails: () -> Void
    let onFailure: (String) -> Void
    @State private var counts: LiveValue<InlineActivityCounts>
    @FocusState private var typing: Bool

    init(services: AppServices, taskLocalId: String, onAllDetails: @escaping () -> Void, onFailure: @escaping (String) -> Void) {
        self.services = services
        self.taskLocalId = taskLocalId
        self.onAllDetails = onAllDetails
        self.onFailure = onFailure
        let store = services.store, id = taskLocalId
        _counts = State(initialValue: LiveValue(initial: InlineActivityCounts()) {
            observeStore(store, kinds: [.tasks, .comments]) { reading in
                try InlineActivityCounts(files: reading.attachments(forTask: id).count, comments: reading.comments(forTask: id).count)
            }
        })
    }

    var body: some View {
        HStack(spacing: 10) {
            if counts.value.files > 0 {
                Button(action: onAllDetails) {
                    CriaChip(text: Self.count(counts.value.files, "file"), systemImage: "paperclip", tint: Color(.mutedForeground))
                        .touchExpanded(vertical: 9)
                }
                .accessibilityHint("Opens all details")
            }
            if counts.value.comments > 0 {
                Button(action: onAllDetails) {
                    CriaChip(
                        text: Self.count(counts.value.comments, "comment"), systemImage: "bubble.left", tint: Color(.mutedForeground)
                    )
                    .touchExpanded(vertical: 9)
                }
                .accessibilityHint("Opens all details")
            }
            TextField("Add a comment", text: CommentDrafts.shared.binding(for: taskLocalId))
                .textFieldStyle(.plain)
                .font(Theme.chip)
                .focused($typing)
                .submitLabel(.send)
                .onSubmit(send)
        }
        .buttonStyle(.plain)
        .task { await counts.run() }
    }

    private static func count(_ value: Int, _ noun: String) -> String {
        "\(value) \(noun)\(value == 1 ? "" : "s")"
    }

    /// Plain text becomes one paragraph of HTML, as the comment editor would store it.
    private func send() {
        let text = CommentDrafts.shared[taskLocalId].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let escaped = text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        do {
            try services.store.createComment(taskLocalId: taskLocalId, comment: "<p>\(escaped)</p>")
            CommentDrafts.shared[taskLocalId] = ""
        } catch {
            onFailure(ErrorMessage.text(for: error))
        }
    }
}

/// How many files and comments a task has, for the open card.
struct InlineActivityCounts: Equatable, Sendable {
    var files = 0
    var comments = 0
}
