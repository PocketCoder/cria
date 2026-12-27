import Foundation
#if canImport(os)
import os
#endif

/// What a pull had to leave out. One project or board failing must not stop the rest, and one unreadable row must not
/// lose the list, so the pull carries on; it notes the gap here, and the coordinator shows it once the step ends.
final class SyncIssues: @unchecked Sendable {
    /// A piece of a larger pull that can fail on its own.
    enum Part: CaseIterable {
        case savedFilter, projectViews, boardColumns, archivedProject

        func label(_ count: Int) -> String {
            switch self {
            case .savedFilter: count == 1 ? "a saved filter" : "\(count) saved filters"
            case .projectViews: count == 1 ? "the views of a project" : "the views of \(count) projects"
            case .boardColumns: count == 1 ? "the columns of a board" : "the columns of \(count) boards"
            case .archivedProject: count == 1 ? "the tasks of an archived project" : "the tasks of \(count) archived projects"
            }
        }
    }

    /// A row in a server list.
    enum Item: String, CaseIterable {
        case project, savedFilter = "saved filter", label, task, view, bucket = "column"

        func label(_ count: Int) -> String { count == 1 ? "1 \(rawValue)" : "\(count) \(rawValue)s" }
    }

    private let lock = NSLock()
    private var failures: [Part: [any Error]] = [:]
    private var unreadable: [Item: Int] = [:]

    /// Notes a failed part. Something deleted or no longer shared (404, 403) is not a sync problem, so it is only
    /// logged, and a cancelled pull has nothing to say.
    func record(_ part: Part, _ error: any Error) {
        if error is CancellationError { return }
        Self.log("skipped \(part.label(1))", error)
        if let status = (error as? ApiError)?.status, status == 404 || status == 403 { return }
        lock.withLock { failures[part, default: []].append(error) }
    }

    /// Notes a row this build cannot decode.
    func recordUnreadable(_ item: Item, _ error: any Error) {
        Self.log("unreadable \(item.rawValue)", error)
        lock.withLock { unreadable[item, default: 0] += 1 }
    }

    /// One sentence per kind of gap noted since the last call.
    func takeMessages() -> [String] {
        let (failed, unread) = lock.withLock {
            defer {
                failures = [:]
                unreadable = [:]
            }
            return (failures, unreadable)
        }
        let skipped = Part.allCases.compactMap { part -> String? in
            guard let errors = failed[part], let first = errors.first else { return nil }
            return "Could not refresh \(part.label(errors.count)). \(ErrorMessage.text(for: first))"
        }
        let undecoded = Item.allCases.compactMap { item in
            unread[item].map { "Could not read \(item.label($0)) from the server." }
        }
        return skipped + undecoded
    }

    private static func log(_ what: String, _ error: any Error) {
        #if canImport(os)
        Logger(subsystem: "io.cria.app", category: "sync").error("\(what, privacy: .public): \(String(describing: error))")
        #endif
    }
}

extension Puller {
    /// Runs one part of a larger pull. A failure is noted and gives nil, so the rest still go ahead.
    @discardableResult
    func attempt<T>(_ part: SyncIssues.Part, _ work: () async throws -> T) async -> T? {
        do {
            return try await work()
        } catch {
            issues.record(part, error)
            return nil
        }
    }

    /// The row, or nil with a note when this build cannot read it.
    func readable<T: Decodable>(_ data: Data, as item: SyncIssues.Item) -> T? {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            issues.recordUnreadable(item, error)
            return nil
        }
    }

    /// The rows this build can read, each with the server's own JSON.
    func readableRows<T: Decodable>(_ raws: [Data], as item: SyncIssues.Item) -> [(payload: T, rawJSON: String)] {
        raws.compactMap { data in
            readable(data, as: item).map { ($0, String(bytes: data, encoding: .utf8) ?? "") }
        }
    }
}
