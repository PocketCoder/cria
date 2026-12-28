import XCTest
@testable import CriaKit

/// Text not sent yet survives the app closing, and goes with the account.
final class DraftTests: XCTestCase {
    private func makeDefaults() throws -> UserDefaults {
        let name = "drafts-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: name) }
        return try XCTUnwrap(UserDefaults(suiteName: name))
    }

    func testQuickAddDraftComesBackWhole() throws {
        let defaults = try makeDefaults()
        var draft = QuickAddDraft()
        draft.line = "Buy milk !3"
        draft.note = "Two pints"
        draft.subtasks = ["Oat"]
        draft.dueISO = "2026-12-28T12:00:00Z"
        draft.labelTitles = ["Shop"]
        draft.reminders = [.beforeDue(seconds: 300), .atTime("2026-12-28T09:00:00Z"), .daysBeforeDue(days: 1, minute: nil)]
        draft.pickedProjectId = "project"
        draft.queue = [QuickAddBatchItem(input: TaskInput(title: "Bread", projectLocalId: "project"), subtaskTitles: ["Rye"])]
        draft.save(to: defaults)
        XCTAssertEqual(QuickAddDraft.load(from: defaults), draft)
    }

    func testEmptyDraftClearsTheStoredOne() throws {
        let defaults = try makeDefaults()
        var draft = QuickAddDraft()
        draft.note = "Something"
        draft.save(to: defaults)
        draft.note = " "
        draft.dueISO = "2026-12-28T12:00:00Z"
        draft.save(to: defaults)
        XCTAssertNil(QuickAddDraft.load(from: defaults))
        XCTAssertNil(defaults.object(forKey: QuickAddDraft.defaultsKey))
    }

    func testUnreadableDraftIsIgnored() throws {
        let defaults = try makeDefaults()
        defaults.set(Data("nonsense".utf8), forKey: QuickAddDraft.defaultsKey)
        XCTAssertNil(QuickAddDraft.load(from: defaults))
    }

    func testCommentDraftsAreKeptPerTaskAndForgottenWithTheAccount() throws {
        let defaults = try makeDefaults()
        CommentDraftStore.save(["a": "First", "b": "Second"], to: defaults)
        XCTAssertEqual(CommentDraftStore.load(from: defaults), ["a": "First", "b": "Second"])
        XCTAssertTrue(LocalDataWipe.accountDefaultsKeys.contains(CommentDraftStore.defaultsKey))
        XCTAssertTrue(LocalDataWipe.accountDefaultsKeys.contains(QuickAddDraft.defaultsKey))
        CommentDraftStore.save([:], to: defaults)
        XCTAssertNil(defaults.object(forKey: CommentDraftStore.defaultsKey))
    }
}
