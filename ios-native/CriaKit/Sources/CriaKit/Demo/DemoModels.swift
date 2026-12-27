#if DEBUG
import Foundation

/// A day counted from today, with a time unless it is all day.
struct DemoDay: Sendable {
    let offset: Int
    var hour: Int?
    var minute = 0

    static func day(_ offset: Int) -> DemoDay { DemoDay(offset: offset) }
    static func at(_ offset: Int, _ hour: Int, _ minute: Int = 0) -> DemoDay {
        DemoDay(offset: offset, hour: hour, minute: minute)
    }

    func iso(now: Date) -> String {
        let calendar = Calendar.cria
        let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) ?? now
        guard let hour else { return DueDates.allDayISO(for: day) }
        return DueDates.timedISO(calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day)
    }
}

struct DemoLabel: Sendable {
    let id: Int
    let title: String
    let colour: String

    var json: [String: Any] { ["id": id, "title": title, "hex_color": colour] }
}

struct DemoPerson: Sendable {
    let id: Int
    let name: String
    let username: String

    var json: [String: Any] { ["id": id, "name": name, "username": username] }
}

struct DemoComment: Sendable {
    let author: Int
    let text: String
    let hoursAgo: Double
}

struct DemoProject: Sendable {
    let id: Int
    let title: String
    let colour: String
    var parent = 0
    var favourite = false
    var columns = ["To do", "In progress", "Done"]

    var json: [String: Any] {
        [
            "id": id, "title": title, "hex_color": colour, "parent_project_id": parent, "is_favorite": favourite,
            "is_archived": false, "position": Double(id) * 100
        ]
    }

    private var boardId: Int { id * 10 + 4 }

    func bucketId(_ column: Int) -> Int { boardId * 10 + column + 1 }

    var views: [[String: Any]] {
        ["list", "gantt", "table", "kanban"].enumerated().map { index, kind in
            var view: [String: Any] = [
                "id": id * 10 + index + 1, "title": kind == "kanban" ? "Board" : kind.capitalized, "project_id": id,
                "view_kind": kind, "position": Double(index + 1) * 100, "bucket_configuration_mode": "none"
            ]
            if kind == "kanban" {
                view["bucket_configuration_mode"] = "manual"
                view["default_bucket_id"] = bucketId(0)
                view["done_bucket_id"] = bucketId(columns.count - 1)
            }
            return view
        }
    }

    var buckets: [[String: Any]] {
        columns.enumerated().map { index, title in
            ["id": bucketId(index), "title": title, "project_view_id": boardId, "position": Double(index + 1) * 100, "limit": 0]
        }
    }
}

struct DemoTask: Sendable {
    let id: Int
    let project: Int
    let title: String
    var due: DemoDay?
    var starts: DemoDay?
    var ends: DemoDay?
    var priority = 0
    var labels: [Int] = []
    var people: [Int] = []
    var done = false
    var favourite = false
    /// Index of the board column.
    var column = 0
    /// Attachment id of the cover image, 0 for none.
    var cover = 0
    var notes = ""
    var progress = 0.0
    var repeatDays = 0
    var parent: Int?
    /// Tasks that cannot start before this one ends.
    var blocks: [Int] = []
    var comments: [DemoComment] = []

    func json(now: Date) -> [String: Any] {
        var body: [String: Any] = [
            "id": id, "project_id": project, "title": title, "description": notes, "done": done, "priority": priority,
            "is_favorite": favourite, "percent_done": progress, "position": Double(id) * 100, "hex_color": "",
            "repeat_after": repeatDays * 86_400, "identifier": "#\(id)", "cover_image_attachment_id": cover,
            "created": DemoDay.at(-12, 9).iso(now: now), "updated": DemoDay.at(-1, 17).iso(now: now),
            "labels": DemoContent.labels.filter { labels.contains($0.id) }.map(\.json),
            "assignees": DemoContent.people.filter { people.contains($0.id) }.map(\.json),
            "related_tasks": related
        ]
        if let due { body["due_date"] = due.iso(now: now) }
        if let starts { body["start_date"] = starts.iso(now: now) }
        if let ends { body["end_date"] = ends.iso(now: now) }
        if done { body["done_at"] = DemoDay.at(-1, 16).iso(now: now) }
        if cover > 0 {
            let file: [String: Any] = ["id": cover, "name": "cover.png", "size": 48_200, "mime": "image/png"]
            body["attachments"] = [["id": cover, "task_id": id, "file": file] as [String: Any]]
        }
        body["comments"] = comments.enumerated().map { index, comment in commentJSON(comment, index: index, now: now) }
        return body
    }

    private func commentJSON(_ comment: DemoComment, index: Int, now: Date) -> [String: Any] {
        let time = DueDates.timedISO(now.addingTimeInterval(-comment.hoursAgo * 3600))
        return [
            "id": id * 100 + index, "comment": "<p>\(comment.text)</p>", "created": time, "updated": time,
            "author": DemoContent.people.first { $0.id == comment.author }?.json ?? [:]
        ]
    }

    /// Both directions of each relation, as Vikunja lists them.
    private var related: [String: Any] {
        let all = DemoContent.tasks
        var groups: [String: Any] = [:]
        func add(_ kind: TaskRelationKind, _ others: [DemoTask]) {
            guard !others.isEmpty else { return }
            groups[kind.rawValue] = others.map { other -> [String: Any] in
                ["id": other.id, "title": other.title, "done": other.done, "project_id": other.project]
            }
        }
        add(.subtask, all.filter { $0.parent == id })
        add(.parenttask, all.filter { $0.id == parent })
        add(.blocking, all.filter { blocks.contains($0.id) })
        add(.blocked, all.filter { $0.blocks.contains(id) })
        return groups
    }
}
#endif
