@testable import Cria
import CriaKit
import XCTest

@MainActor
final class QuickAddModelTests: XCTestCase {
    private let suite = "QuickAddModelTests"

    private func makeDefaults() throws -> UserDefaults {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private func makeStore() throws -> CriaStore {
        let store = CriaStore(database: try .inMemory())
        for title in ["Inbox", "Home"] { _ = try store.createProject(ProjectInput(title: title)) }
        return store
    }

    /// Types as the sheet does: the field changes, then the model is told.
    private func type(_ text: String, into model: QuickAddModel) -> Bool {
        let old = model.line
        model.line = text
        return model.lineEdited(from: old, to: text)
    }

    private func project(_ title: String, in store: CriaStore) throws -> String {
        try XCTUnwrap(store.projects().first { $0.title == title }).localId
    }

    func testPickersFollowTheLineUntilSetByHand() throws {
        let store = try makeStore()
        let model = QuickAddModel(defaults: try makeDefaults())
        model.load(from: store, contextProjectId: try project("Inbox", in: store))
        _ = type("Milk !3 +Home", into: model)
        XCTAssertEqual(model.priority, 3)
        XCTAssertEqual(model.projectId, try project("Home", in: store))

        model.pickedPriority = 1
        _ = type("Milk !5", into: model)
        XCTAssertEqual(model.priority, 1, "a picked priority wins over a typed one")
        XCTAssertEqual(model.projectId, try project("Inbox", in: store), "the typed project went, so its pick goes too")
    }

    func testAddingClosesAndForgetsTheDraft() throws {
        let store = try makeStore()
        let defaults = try makeDefaults()
        let model = QuickAddModel(defaults: defaults)
        model.load(from: store)
        _ = type("Pack", into: model)
        model.note = "a < b"
        model.subtaskLine = "Socks !2"
        model.storeDraft(model.draft)
        XCTAssertNotNil(QuickAddDraft.load(from: defaults))

        XCTAssertEqual(model.send(to: store), .close)
        XCTAssertNil(QuickAddDraft.load(from: defaults))
        let tasks = try store.tasks(matching: TaskQuery())
        XCTAssertEqual(Set(tasks.map(\.title)), ["Pack", "Socks"])
        XCTAssertEqual(tasks.first { $0.title == "Pack" }?.description, "<p>a &lt; b</p>")
    }

    func testReturnInAMultiLineFieldIsTakenOut() throws {
        let model = QuickAddModel(defaults: try makeDefaults())
        model.load(from: try makeStore())
        XCTAssertTrue(type("Milk\n", into: model))
        XCTAssertEqual(model.line, "Milk")
        XCTAssertFalse(type("\n", into: model), "nothing to add")
    }

    func testMultipleModeQueuesThenAddsEach() throws {
        let store = try makeStore()
        let defaults = try makeDefaults()
        let model = QuickAddModel(defaults: defaults)
        model.load(from: store)
        model.multiple = true
        XCTAssertTrue(QuickAddModel(defaults: defaults).multiple, "remembered")
        model.addAnother = true
        _ = type("Milk", into: model)
        XCTAssertEqual(model.returnPressed(in: store), .next)
        XCTAssertEqual(model.queue.count, 1)
        XCTAssertTrue(try store.tasks(matching: TaskQuery()).isEmpty)
        _ = model.lineEdited(from: "Milk", to: "")

        _ = type("Eggs", into: model)
        XCTAssertEqual(model.sendLabel, "Add 2 tasks")
        XCTAssertEqual(model.send(to: store), .next)
        XCTAssertTrue(model.queue.isEmpty)
        XCTAssertEqual(model.addedTitle, "Added 2 tasks")
        XCTAssertEqual(Set(try store.tasks(matching: TaskQuery()).map(\.title)), ["Milk", "Eggs"])
    }

    /// Clearing a card that only had notes left the first word typed next without its date, priority or project.
    func testTheLineIsFollowedAfterClearingAnEmptyOne() throws {
        let model = QuickAddModel(defaults: try makeDefaults())
        model.load(from: try makeStore())
        model.note = "only a note"
        model.clear()
        _ = type("Milk !4", into: model)
        XCTAssertEqual(model.priority, 4)
    }

    func testAnUnfinishedTaskComesBack() throws {
        let store = try makeStore()
        let defaults = try makeDefaults()
        let first = QuickAddModel(defaults: defaults)
        first.load(from: store)
        _ = type("Call Sam", into: first)
        first.pickedProjectId = try project("Home", in: store)
        first.storeDraft(first.draft)

        let second = QuickAddModel(defaults: defaults)
        second.load(from: store)
        XCTAssertEqual(second.line, "Call Sam")
        XCTAssertEqual(second.projectId, try project("Home", in: store))

        let linked = QuickAddModel(defaults: defaults)
        linked.load(from: store, initialLine: "From a link")
        XCTAssertEqual(linked.line, "From a link", "a link's text is not replaced by the draft")
    }
}
