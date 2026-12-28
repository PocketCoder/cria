import XCTest
@testable import CriaKit

final class CommentQuoteTests: XCTestCase {
    func testReplyQuotesTheWholeCommentWithMentionsFlattened() {
        let parent = #"<p>Ask <mention-user data-id="sam">@Sam Lee</mention-user> about <strong>this</strong></p>"#
        XCTAssertEqual(
            CommentQuote.reply(quoting: parent, commentId: 7, body: ""),
            #"<blockquote data-comment-id="7"><p>Ask @Sam Lee about <strong>this</strong></p></blockquote><p></p>"#
        )
        XCTAssertEqual(
            CommentQuote.flattenMentions(#"<mention-user data-id="sam" data-label="Sam"></mention-user>"#), "@Sam"
        )
        XCTAssertEqual(CommentQuote.flattenMentions(#"<mention-user data-id="sam"></mention-user>"#), "@sam")
    }

    func testSplitTakesLinkedQuotesAndKeepsPlainOnes() {
        let html = #"<blockquote data-comment-id="7"><p>a</p><blockquote><p>b</p></blockquote></blockquote><p>reply</p>"#
            + "<blockquote><p>plain</p></blockquote>"
        let split = CommentQuote.split(html)
        XCTAssertEqual(split.quotes, [.init(commentId: 7, html: "<p>a</p><blockquote><p>b</p></blockquote>")])
        XCTAssertEqual(split.body, "<p>reply</p><blockquote><p>plain</p></blockquote>")
    }

    func testSplitIgnoresBadIdsAndBlankBodies() {
        let bad = #"<blockquote data-comment-id="abc"><p>x</p></blockquote>"#
        XCTAssertEqual(CommentQuote.split(bad).quotes, [])
        XCTAssertEqual(CommentQuote.split(bad).body, bad)
        let onlyQuote = CommentQuote.split(#"<blockquote data-comment-id="3"><p>x</p></blockquote><p></p>"#)
        XCTAssertEqual(onlyQuote.quotes.map(\.commentId), [3])
        XCTAssertEqual(onlyQuote.body, "")
        XCTAssertEqual(CommentQuote.split("<p>hi</p>").body, "<p>hi</p>")
    }
}
