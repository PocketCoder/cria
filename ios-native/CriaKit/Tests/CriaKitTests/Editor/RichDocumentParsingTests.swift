import XCTest
@testable import CriaKit

/// Lists in quotes, source line breaks and neighbouring mentions.
final class RichDocumentParsingTests: XCTestCase {
    func testListInsideAQuoteAfterAListDoesNotHang() {
        let html = "<ul><li><p>A</p></li></ul><blockquote><ul><li><p>x</p><ul><li><p>B</p></li></ul></li></ul></blockquote>"
        let out = RichDocument(html: html).html()
        XCTAssertTrue(out.contains("A"))
        XCTAssertTrue(out.contains("B"))
        XCTAssertTrue(out.contains("<blockquote>"))
    }

    func testDeepNestedQuoteListAfterShallowListDoesNotHang() {
        let html = "<ul><li><p>A</p></li></ul><blockquote><ul><li><ul><li><p>B</p></li></ul></li></ul></blockquote>"
        let out = RichDocument(html: html).html()
        XCTAssertTrue(out.contains("A"))
        XCTAssertTrue(out.contains("B"))
    }

    func testSourceNewlinesAreSpacesNotBreaks() {
        let document = RichDocumentParser.parse("<p>Hello\nworld</p>")
        XCTAssertEqual(document.blocks.first?.plainText, "Hello world")
    }

    func testBreakTagStillMakesAHardBreak() {
        XCTAssertEqual(RichDocumentParser.parse("<p>a<br>b</p>").blocks.first?.plainText, "a\nb")
    }

    func testAdjacentMentionsStayApart() {
        let html = #"<p><mention-user data-id="sam">@sam</mention-user><mention-user data-id="sam">@sam</mention-user></p>"#
        XCTAssertEqual(RichDocumentParser.parse(html).blocks.first?.runs.count, 2)
    }
}
