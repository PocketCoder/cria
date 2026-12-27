@testable import Cria
import XCTest

@MainActor
final class LiveValueTests: XCTestCase {
    private func live(_ values: [[Int]], onValue: @escaping @MainActor ([Int]) -> Void = { _ in }) -> LiveValue<[Int]> {
        LiveValue(initial: [], onValue: onValue) {
            AsyncStream { continuation in
                for value in values { continuation.yield(value) }
                continuation.finish()
            }
        }
    }

    func testNotLoadedBeforeTheFirstRead() async {
        let value = live([])
        XCTAssertFalse(value.hasLoaded)
        await value.run()
        XCTAssertFalse(value.hasLoaded, "a stream that never gave a value has loaded nothing")
    }

    /// An empty first read equals the starting value, so nothing else changes; the empty state still has to show.
    func testAnEmptyFirstReadCountsAsLoaded() async {
        let value = live([[]])
        await value.run()
        XCTAssertTrue(value.hasLoaded)
        XCTAssertEqual(value.value, [])
    }

    func testAnUnchangedReadIsNotAnnounced() async {
        var announced: [[Int]] = []
        let value = live([[1], [1], [2]]) { announced.append($0) }
        await value.run()
        XCTAssertEqual(announced, [[1], [2]])
        XCTAssertEqual(value.value, [2])
    }
}
