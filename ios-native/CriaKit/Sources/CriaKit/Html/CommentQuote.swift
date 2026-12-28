import Foundation

/// Quote replies, as Vikunja's web client writes them: the whole parent comment inside
/// `<blockquote data-comment-id="{id}">`, then an empty paragraph to type in. The server reads the id to notify the
/// quoted author and the web client links the quote back to its comment.
public enum CommentQuote {
    /// A quote inside a comment: the comment it came from (nil for a plain blockquote) and what it says.
    public struct Quote: Equatable, Sendable {
        public let commentId: Int
        public let html: String
    }

    /// The quote that starts a reply to `html` (comment `commentId`). Mentions become plain `@name` text, so the
    /// reply does not notify everyone the parent mentioned again.
    public static func replyPrefix(quoting html: String, commentId: Int) -> String {
        "<blockquote data-comment-id=\"\(commentId)\">\(flattenMentions(html))</blockquote>"
    }

    /// A reply: the quote, then the user's own text.
    public static func reply(quoting html: String, commentId: Int, body: String) -> String {
        replyPrefix(quoting: html, commentId: commentId) + (body.isEmpty ? "<p></p>" : body)
    }

    /// Takes the top-level linked quotes out of a comment, in order, leaving the rest as the body. A plain
    /// blockquote (no positive integer `data-comment-id`) stays in the body.
    public static func split(_ html: String) -> (quotes: [Quote], body: String) {
        var quotes: [Quote] = []
        var body = ""
        var index = html.startIndex
        while let open = html.range(of: "<blockquote", options: .caseInsensitive, range: index..<html.endIndex) {
            guard let tagEnd = html.range(of: ">", range: open.upperBound..<html.endIndex),
                  let close = matchingClose(in: html, after: tagEnd.upperBound) else { break }
            let tag = String(html[open.lowerBound..<tagEnd.upperBound])
            if let id = commentId(inTag: tag) {
                body += html[index..<open.lowerBound]
                quotes.append(Quote(commentId: id, html: String(html[tagEnd.upperBound..<close.lowerBound])))
            } else {
                body += html[index..<close.upperBound]
            }
            index = close.upperBound
        }
        body += html[index...]
        return (quotes, isBlank(body) ? "" : body)
    }

    /// `<mention-user data-id="sam" data-label="Sam">@Sam</mention-user>` becomes `@Sam` (the label, else the text,
    /// else the id).
    static func flattenMentions(_ html: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: "<mention-user\\b([^>]*)>(.*?)</mention-user>", options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) else { return html }
        var output = ""
        var last = html.startIndex
        for match in regex.matches(in: html, range: NSRange(html.startIndex..., in: html)) {
            guard let whole = Range(match.range, in: html), let attrs = Range(match.range(at: 1), in: html),
                  let inner = Range(match.range(at: 2), in: html) else { continue }
            output += html[last..<whole.lowerBound]
            let attributes = String(html[attrs])
            let text = HTMLEntities.decode(String(html[inner]).replacingOccurrences(
                of: "<[^>]+>", with: "", options: .regularExpression
            ))
            let name = [attribute("data-label", in: attributes), text, attribute("data-id", in: attributes)]
                .compactMap { $0?.trimmingCharacters(in: .whitespaces) }
                .first { !$0.isEmpty && $0 != "@" }
            if let name {
                let bare = String(name.drop { $0 == "@" })
                output += HTMLEntities.encode("@" + bare)
            }
            last = whole.upperBound
        }
        output += html[last...]
        return output
    }

    private static func attribute(_ name: String, in attributes: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "\(name)\\s*=\\s*\"([^\"]*)\"", options: .caseInsensitive),
              let match = regex.firstMatch(in: attributes, range: NSRange(attributes.startIndex..., in: attributes)),
              let range = Range(match.range(at: 1), in: attributes) else { return nil }
        return HTMLEntities.decode(String(attributes[range]))
    }

    private static func commentId(inTag tag: String) -> Int? {
        guard let value = attribute("data-comment-id", in: tag), let id = Int(value), id > 0 else { return nil }
        return id
    }

    /// The `</blockquote>` that closes the one just opened, counting nested quotes.
    private static func matchingClose(in html: String, after start: String.Index) -> Range<String.Index>? {
        var depth = 1
        var index = start
        while index < html.endIndex {
            let nextOpen = html.range(of: "<blockquote", options: .caseInsensitive, range: index..<html.endIndex)
            guard let nextClose = html.range(of: "</blockquote>", options: .caseInsensitive, range: index..<html.endIndex) else {
                return nil
            }
            if let nextOpen, nextOpen.lowerBound < nextClose.lowerBound {
                depth += 1
                index = nextOpen.upperBound
            } else {
                depth -= 1
                if depth == 0 { return nextClose }
                index = nextClose.upperBound
            }
        }
        return nil
    }

    private static func isBlank(_ html: String) -> Bool {
        html.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
