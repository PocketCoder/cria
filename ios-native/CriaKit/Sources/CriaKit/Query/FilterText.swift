import Foundation

/// Converts filter text between the form people type (camelCase fields, label and project titles) and the form
/// Vikunja stores and validates (snake_case fields, label and project ids). Mirrors the web client's
/// `transformFilterStringForApi` and `transformFilterStringFromApi`. The local compiler accepts both forms.
public enum FilterText {
    /// Ids for the titles a filter may name.
    public struct Names: Sendable {
        public var labels: [String: Int]
        public var projects: [String: Int]

        public init(labels: [String: Int] = [:], projects: [String: Int] = [:]) {
            self.labels = labels
            self.projects = projects
        }

        var labelTitles: [Int: String] { Dictionary(labels.map { ($1, $0) }, uniquingKeysWith: { first, _ in first }) }
        var projectTitles: [Int: String] { Dictionary(projects.map { ($1, $0) }, uniquingKeysWith: { first, _ in first }) }
    }

    private static let toApi: [String: String] = [
        "dueDate": "due_date", "startDate": "start_date", "endDate": "end_date", "doneAt": "done_at",
        "percentDone": "percent_done", "repeatAfter": "repeat_after", "hexColor": "hex_color",
        "bucketId": "bucket_id", "createdById": "created_by_id", "createdBy": "created_by"
    ]
    private static let fromApiNames: [String: String] = Dictionary(
        toApi.filter { $0.key != "createdBy" }.map { ($1, $0) }, uniquingKeysWith: { first, _ in first }
    ).merging(["project_id": "project"]) { first, _ in first }

    /// The text to send to the server. Titles with no known id are left as typed.
    public static func forApi(_ query: String, names: Names) -> String {
        rewrite(query, field: { toApi[$0] ?? $0 }, value: { field, value in
            switch field {
            case "labels": ids(value, names.labels)
            case "project", "project_id": ids(value, names.projects)
            default: nil
            }
        })
    }

    /// The text to show in an editor. Ids with no known title are left as numbers.
    public static func fromApi(_ query: String, names: Names) -> String {
        let labelTitles = names.labelTitles
        let projectTitles = names.projectTitles
        return rewrite(query, field: { fromApiNames[$0] ?? $0 }, value: { field, value in
            switch field {
            case "labels": titles(value, labelTitles)
            case "project", "project_id": titles(value, projectTitles)
            default: nil
            }
        })
    }

    /// Rebuilds `query`, renaming field spans and replacing value spans that follow them. `value` gets the field
    /// as written and the value text, and returns nil to keep it.
    private static func rewrite(
        _ query: String, field rename: (String) -> String, value replace: (String, String) -> String?
    ) -> String {
        let chars = Array(query)
        var output = ""
        var cursor = 0
        var lastField: String?
        for span in highlightSpans(query) {
            output += String(chars[cursor..<span.start])
            let text = String(chars[span.start..<span.end])
            switch span.kind {
            case .field:
                lastField = text
                output += rename(text)
            case .value:
                output += lastField.flatMap { replace($0, text) } ?? text
            case .logical:
                lastField = nil
                output += text
            default:
                output += text
            }
            cursor = span.end
        }
        output += String(chars[cursor...])
        return output
    }

    /// `urgent` or `'urgent, home'` as ids, when every title is known.
    private static func ids(_ value: String, _ known: [String: Int]) -> String? {
        let items = unquoted(value).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let mapped = items.compactMap { Int($0) ?? known[$0] ?? caseInsensitive($0, known) }
        guard !items.isEmpty, mapped.count == items.count, items.contains(where: { Int($0) == nil }) else { return nil }
        return mapped.map(String.init).joined(separator: ", ")
    }

    private static func caseInsensitive(_ title: String, _ known: [String: Int]) -> Int? {
        known.first { $0.key.caseInsensitiveCompare(title) == .orderedSame }?.value
    }

    /// A bare id as its title, quoted when the title would not lex as one word.
    private static func titles(_ value: String, _ known: [Int: String]) -> String? {
        guard let id = Int(value), let title = known[id] else { return nil }
        let plain = title.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "_/+-".contains($0)) }
            && title.first.map { $0.isLetter || $0 == "_" } == true
            && !["in", "like", "not"].contains(title.lowercased())
        if plain { return title }
        return title.contains("'") ? "\"\(title)\"" : "'\(title)'"
    }

    private static func unquoted(_ value: String) -> String {
        guard let first = value.first, first == "'" || first == "\"" else { return value }
        var inner = value.dropFirst()
        if inner.last == first { inner = inner.dropLast() }
        return String(inner)
    }
}

extension CriaStore {
    /// The label and project ids known on this device, for `FilterText`.
    public func filterNames() -> FilterText.Names {
        var names = FilterText.Names()
        for label in (try? labels()) ?? [] {
            if let id = label.serverId, names.labels[label.title] == nil { names.labels[label.title] = id }
        }
        for project in (try? projects()) ?? [] {
            if let id = project.serverId, names.projects[project.title] == nil { names.projects[project.title] = id }
        }
        return names
    }
}
