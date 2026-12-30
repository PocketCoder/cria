import XCTest
@testable import CriaKit

/// Markup hidden from the sanitiser, and entities decoded once.
final class HTMLSafetyTests: XCTestCase {
    func testPrependCharacterCannotHideMarkup() {
        let out = HTMLSanitizer.sanitize("\u{0600}<img src=x onerror=alert(1)>")
        XCTAssertFalse(out.contains("onerror"))
        // NSString, not String.contains: the prepend character and "<" are one Character, so a String search misses it.
        XCTAssertNotEqual((out as NSString).range(of: "<img").location, NSNotFound)
    }

    func testPrependCharacterCannotHideAnIframe() {
        XCTAssertFalse(HTMLSanitizer.sanitize("a\u{0600}<iframe src=x></iframe>b").contains("iframe"))
        XCTAssertFalse(HTMLSanitizer.sanitize("\u{0600}<meta http-equiv=refresh content=0>").contains("meta"))
    }

    func testKeepsPlainTextAttributesWithColons() {
        let out = HTMLSanitizer.sanitize(#"<img src="https://x.test/a.png" alt="Diagram:flow" title="Note:x">"#)
        XCTAssertTrue(out.contains(#"alt="Diagram:flow""#))
        XCTAssertTrue(out.contains(#"title="Note:x""#))
    }

    func testEntityEncodedJavascriptUrlsAreDropped() {
        XCTAssertFalse(HTMLSanitizer.sanitize(#"<img data-src="javascript&#58;alert(1)" src="https://x.test/a.png">"#).contains("data-src"))
        XCTAssertFalse(HTMLSanitizer.sanitize(#"<a href="javascript&#x3a;alert(1)">x</a>"#).contains("href=\"javascript"))
        XCTAssertFalse(HTMLSanitizer.sanitize(#"<a href="jav&#97;script:alert(1)">x</a>"#).contains("href=\"jav"))
    }

    func testSanitiserKeepsDataImagesButNotSVG() {
        let png = HTMLSanitizer.sanitize(#"<p><img src="data:image/png;base64,AAAA"></p>"#)
        XCTAssertTrue(png.contains("data:image/png"))
        let svg = HTMLSanitizer.sanitize(#"<p><img src="data:image/svg+xml;base64,AAAA"></p>"#)
        XCTAssertFalse(svg.contains("data:image/svg"))
        let link = HTMLSanitizer.sanitize("<a href=\"\nhttps://example.com\">x</a>")
        XCTAssertTrue(link.contains("href"))
    }

    func testEntitiesAreDecodedOnce() {
        XCTAssertEqual(HTMLEntities.decode("&#38;lt;"), "&lt;")
        XCTAssertEqual(HTMLEntities.decode("&#38;amp;"), "&amp;")
        XCTAssertEqual(HTMLEntities.decode("&amp;lt;"), "&lt;")
    }

    func testCommonNamedAndNumericEntities() {
        XCTAssertEqual(HTMLEntities.decode("a&mdash;b&hellip;"), "a\u{2014}b\u{2026}")
        XCTAssertEqual(HTMLEntities.decode("&#x41;&#66;&lt;&gt;&quot;&apos;"), "AB<>\"'")
    }

    func testUnknownOrBrokenReferencesStayLiteral() {
        XCTAssertEqual(HTMLEntities.decode("fish & chips"), "fish & chips")
        XCTAssertEqual(HTMLEntities.decode("&bogus; &#0; &#xD800; &#;"), "&bogus; &#0; &#xD800; &#;")
        XCTAssertEqual(HTMLEntities.decode("AT&T;"), "AT&T;")
    }

    func testAttributeTextDecodesAmpersandsOnce() {
        XCTAssertEqual(HTMLAttributeText.decode("https://example.org/a.png?w=1&amp;h=2"), "https://example.org/a.png?w=1&h=2")
        XCTAssertEqual(HTMLAttributeText.decode("?q=&amp;lt;"), "?q=&lt;")
    }
}
