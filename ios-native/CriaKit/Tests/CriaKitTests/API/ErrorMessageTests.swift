import Foundation
import XCTest
@testable import CriaKit

/// What a screen shows for a thrown error: never a type dump.
final class ErrorMessageTests: XCTestCase {
    func testSelfDescribingErrorsShowTheirMessage() {
        XCTAssertEqual(ErrorMessage.text(for: ApiError(status: 400, code: 1, message: "Bad title", retryable: false)), "Bad title")
        XCTAssertEqual(ErrorMessage.text(for: NetworkError("The Internet connection appears to be offline.")),
                       "The Internet connection appears to be offline.")
    }

    func testErrorsThatUsedToPrintTheirTypeNowReadAsSentences() {
        XCTAssertEqual(ErrorMessage.text(for: AuthRequiredError()), "You are signed out. Sign in again to continue.")
        XCTAssertFalse(ErrorMessage.text(for: CriaStoreError.notFound("abc")).contains("notFound"))
        XCTAssertFalse(ErrorMessage.text(for: ViewError.parentNotFound(4)).contains("parentNotFound"))
        XCTAssertEqual(ErrorMessage.text(for: LabelEditError.emptyTitle), "A label needs a name.")
    }

    func testDecodingFailuresDoNotDumpTheirContext() throws {
        do {
            _ = try JSONDecoder().decode([Int].self, from: Data("{}".utf8))
            XCTFail("expected a decoding error")
        } catch {
            let text = ErrorMessage.text(for: error)
            XCTAssertTrue(text.hasPrefix("The server sent a reply Cria could not read."))
            XCTAssertFalse(text.contains("codingPath"))
        }
    }

    func testCancellation() {
        XCTAssertEqual(ErrorMessage.text(for: CancellationError()), "Cancelled.")
    }

    func testAnUndescribedErrorNamesItsTypeOnly() {
        struct Opaque: Error {}
        XCTAssertEqual(ErrorMessage.text(for: Opaque()), "Something unexpected happened (Opaque).")
    }
}
