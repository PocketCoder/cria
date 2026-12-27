@testable import Cria
import XCTest

@MainActor
final class ReadOnceTests: XCTestCase {
    func testReadsOncePerKey() {
        let titles = ReadOnce<String, String>()
        var reads = 0
        func title(_ key: String) -> String {
            titles.value(for: key) {
                reads += 1
                return "Title \(key)"
            }
        }
        XCTAssertEqual(title("a"), "Title a")
        XCTAssertEqual(title("a"), "Title a")
        XCTAssertEqual(reads, 1)
        XCTAssertEqual(title("b"), "Title b", "another key is read for itself")
        XCTAssertEqual(reads, 2)
    }

    /// A missing row is an answer too, and must not be looked up again on every pass.
    func testRemembersNil() {
        let rows = ReadOnce<String, String?>()
        var reads = 0
        for _ in 0..<3 {
            XCTAssertNil(rows.value(for: "gone") {
                reads += 1
                return nil
            })
        }
        XCTAssertEqual(reads, 1)
    }
}
