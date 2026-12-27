import CriaKit
import SwiftUI

/// The comment a reply quotes, for the composer's preview.
struct CommentComposerQuote {
    let author: String
    let html: String
}

/// A quoted comment (design: comment reply option A, the whole comment quoted): a bar, the author with a jump to the
/// original, then the quoted text. A quote whose comment is gone says so and has no jump.
struct CommentQuoteCard: View {
    /// Nil when the quoted comment was deleted.
    let author: String?
    let html: String
    let services: AppServices
    var onJump: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5).fill(Color(.primary).opacity(0.5)).frame(width: 3)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "arrowshape.turn.up.left").font(Theme.footnote)
                    Text(author ?? "Deleted comment").font(Theme.footnote.weight(.semibold))
                    Spacer(minLength: 0)
                    if let onJump {
                        Button(action: onJump) {
                            Image(systemName: "arrow.up")
                                .font(Theme.footnote.weight(.semibold))
                                .criaHitTarget(drawn: 14, keepsLayout: true)
                        }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Go to the quoted comment")
                    }
                }
                .foregroundStyle(Color(.mutedForeground))
                RichTextView(html: html, services: services)
            }
        }
        .padding(10)
        .background(Color(.muted), in: RoundedRectangle(cornerRadius: Theme.controlRadius))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(author.map { "Quoting \($0)" } ?? "Quoting a deleted comment")
    }
}

/// A comment's text with its quotes drawn as cards above it.
struct CommentBodyView: View {
    let comment: CommentRecord
    /// The whole thread, to find who wrote a quoted comment.
    let thread: [CommentRecord]
    let services: AppServices
    let state: TaskDetailPresentation

    var body: some View {
        let split = CommentQuote.split(comment.comment)
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(split.quotes.enumerated()), id: \.offset) { _, quote in
                let parent = thread.first { $0.serverId == quote.commentId }
                CommentQuoteCard(
                    author: parent.map { $0.authorName ?? "You" }, html: quote.html, services: services,
                    onJump: parent == nil ? nil : { state.jumpToComment = quote.commentId }
                )
            }
            if split.quotes.isEmpty {
                RichTextView(html: comment.comment, services: services)
            } else if !split.body.isEmpty {
                RichTextView(html: split.body, services: services)
            }
        }
    }
}

/// The anchor a comment row scrolls to (`comment-{id}`, as the web client's links).
enum CommentAnchor {
    static func id(_ serverId: Int) -> String { "comment-\(serverId)" }
}
