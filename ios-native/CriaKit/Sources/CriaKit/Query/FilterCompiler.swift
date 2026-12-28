import Foundation
import GRDB

/// A bound SQL parameter. Whole numbers bind as integers so `server_id = ?` compares exactly.
public enum FilterParam: Equatable, Sendable {
    case integer(Int)
    case real(Double)
    case text(String)

    var databaseValue: DatabaseValue {
        switch self {
        case .integer(let value): value.databaseValue
        case .real(let value): value.databaseValue
        case .text(let value): value.databaseValue
        }
    }
}

/// A WHERE fragment (aliases `t` for tasks, no leading `WHERE`) and its positional parameters.
public struct CompiledFilter: Equatable, Sendable {
    public let whereClause: String
    public let params: [FilterParam]

    var arguments: StatementArguments {
        let values: [(any DatabaseValueConvertible)?] = params.map { $0.databaseValue }
        return StatementArguments(values)
    }
}

public enum FilterCompileError: Error, Equatable, Sendable, CustomStringConvertible {
    case unknownField(String)

    public var description: String {
        switch self {
        case .unknownField(let field): "The filter uses a field Cria does not know: \(field)."
        }
    }
}

private let fieldColumns: [String: String] = [
    "done": "t.done",
    "priority": "t.priority",
    "percentDone": "t.percent_done",
    "dueDate": "t.due_date",
    "startDate": "t.start_date",
    "endDate": "t.end_date",
    "doneAt": "t.done_at",
    "created": "t.created_at",
    "updated": "t.updated_at",
    // Filterable on Vikunja's API, though its web client does not offer them.
    "id": "t.server_id",
    "title": "t.title",
    "description": "t.description",
    "repeatAfter": "t.repeat_after",
    "createdById": "t.created_by_id",
    "position": "t.position",
    // The number after the identifier's prefix ("PROJ-42" or "#42").
    "index": "CAST(substr(t.identifier, length(rtrim(t.identifier, '0123456789')) + 1) AS INTEGER)"
]

/// Vikunja stores and runs filters with snake_case names (`due_date`); its web client shows camelCase (`dueDate`).
/// Both spellings work here, as on the server.
func canonicalFilterField(_ field: String) -> String {
    switch field {
    case "due_date": "dueDate"
    case "start_date": "startDate"
    case "end_date": "endDate"
    case "done_at": "doneAt"
    case "percent_done": "percentDone"
    case "repeat_after": "repeatAfter"
    case "created_by_id": "createdById"
    case "hex_color": "hexColor"
    case "bucket_id": "bucketId"
    case "project_id": "project"
    case "createdBy": "created_by"
    default: field
    }
}

private struct FilterSQL {
    var clauses: [String] = []
    var params: [FilterParam] = []
}

/// Compiles a parsed filter to SQL over `tasks t`. A nil AST gives an empty fragment.
public func compileFilter(_ ast: FilterNode?, includeNulls: Bool) throws -> CompiledFilter {
    guard let ast else { return CompiledFilter(whereClause: "", params: []) }
    var sql = FilterSQL()
    try compileNode(ast, includeNulls: includeNulls, into: &sql)
    return CompiledFilter(whereClause: sql.clauses.joined(separator: " AND "), params: sql.params)
}

private func compileNode(_ node: FilterNode, includeNulls: Bool, into sql: inout FilterSQL) throws {
    switch node {
    case .clause(let clause):
        try compileClause(clause, includeNulls: includeNulls, into: &sql)
    case .group(let group):
        var parts: [String] = []
        var groupParams: [FilterParam] = []
        for child in group.children {
            var childSQL = FilterSQL()
            try compileNode(child, includeNulls: includeNulls, into: &childSQL)
            parts.append(childSQL.clauses.joined(separator: " AND "))
            groupParams += childSQL.params
        }
        let joined = parts.filter { !$0.isEmpty }
        guard !joined.isEmpty else { return }
        let keyword = group.logic == .disjunction ? "OR" : "AND"
        sql.clauses.append(joined.count == 1 ? joined[0] : "(" + joined.joined(separator: " \(keyword) ") + ")")
        sql.params += groupParams
    }
}

private func compileClause(_ clause: FilterClause, includeNulls: Bool, into sql: inout FilterSQL) throws {
    let field = canonicalFilterField(clause.field)
    if let column = fieldColumns[field] {
        compileScalar(clause, column: column, includeNulls: includeNulls, into: &sql)
        return
    }
    switch field {
    case "reminders":
        compileReminders(clause, into: &sql)
    case "assignees":
        compileMembership(clause, subquery: assigneesSubquery, into: &sql)
    case "labels":
        compileLabels(clause, into: &sql)
    case "project":
        compileProject(clause, into: &sql)
    case "created_by":
        compileCreatedBy(clause, into: &sql)
    case "hexColor":
        compileHexColor(clause, into: &sql)
    case "bucketId":
        compileBucket(clause, into: &sql)
    default:
        throw FilterCompileError.unknownField(clause.field)
    }
}

// MARK: - Values

private extension FilterOperator {
    var sqlOperator: String {
        switch self {
        case .like: "LIKE"
        case .inList: "IN"
        case .notInList: "NOT IN"
        default: rawValue
        }
    }

    var isList: Bool {
        self == .inList || self == .notInList
    }
}

private func sqlParams(_ value: FilterValue) -> [FilterParam] {
    switch value {
    case .number(let number):
        if number == number.rounded(), abs(number) < 9e15 {
            return [.integer(Int(number))]
        }
        return [.real(number)]
    case .boolean(let flag):
        return [.integer(flag ? 1 : 0)]
    case .string(let text):
        return [.text(text)]
    case .dateMath(_, let resolved):
        return [.text(resolved)]
    case .array(let values):
        return values.flatMap(sqlParams)
    }
}

private func placeholders(_ count: Int) -> String {
    Array(repeating: "?", count: count).joined(separator: ", ")
}

// MARK: - Clause kinds

private func compileScalar(_ clause: FilterClause, column: String, includeNulls: Bool, into sql: inout FilterSQL) {
    var params = sqlParams(clause.value)
    // Vikunja's `like` matches anywhere in the text.
    if clause.comparison == .like {
        params = params.map { param in
            if case .text(let text) = param { return .text("%\(text)%") }
            if case .integer(let number) = param { return .text("%\(number)%") }
            return param
        }
    }
    let sqlOp = clause.comparison.sqlOperator
    if clause.comparison.isList {
        let expression = "\(column) \(sqlOp) (\(placeholders(params.count)))"
        sql.clauses.append(includeNulls ? "(\(column) IS NULL OR \(expression))" : expression)
        sql.params += params
        return
    }
    guard params.count == 1 else { return }
    let expression = "\(column) \(sqlOp) ?"
    let isEquality = clause.comparison == .equal || clause.comparison == .notEqual
    sql.clauses.append(includeNulls && !isEquality ? "(\(column) IS NULL OR \(expression))" : expression)
    sql.params += params
}

private func compileReminders(_ clause: FilterClause, into sql: inout FilterSQL) {
    let params = sqlParams(clause.value)
    let base = "EXISTS (SELECT 1 FROM task_reminders tr WHERE tr.task_local_id = t.local_id AND tr.reminder"
    let sqlOp = clause.comparison.sqlOperator
    if clause.comparison.isList {
        sql.clauses.append("\(base) \(sqlOp) (\(placeholders(params.count))))")
        sql.params += params
        return
    }
    guard let first = params.first else { return }
    sql.clauses.append("\(base) \(sqlOp) ?)")
    sql.params.append(first)
}

private let assigneesSubquery = "SELECT 1 FROM task_assignees ta WHERE ta.task_local_id = t.local_id AND ta.username"
private let labelsBase = "SELECT 1 FROM task_labels tl JOIN labels l ON l.local_id = tl.label_local_id "
    + "WHERE tl.task_local_id = t.local_id AND tl.deleted = 0 AND"

/// Vikunja's web client saves labels as ids (`labels in 3, 5`); typed queries use titles. Numbers match the
/// label's server id, text its title.
private func labelMatch(_ param: FilterParam) -> String {
    if case .text = param { return "l.title = ?" }
    return "l.server_id = ?"
}

private func compileLabels(_ clause: FilterClause, into sql: inout FilterSQL) {
    let params = splitListParams(sqlParams(clause.value))
    guard !params.isEmpty else { return }
    let any = "EXISTS (\(labelsBase) (\(params.map(labelMatch).joined(separator: " OR "))))"
    switch clause.comparison {
    case .inList, .equal:
        sql.clauses.append(any)
    case .notInList, .notEqual:
        sql.clauses.append("NOT " + any)
    default:
        return
    }
    sql.params += params
}

/// A quoted list (`in 'a, b'`) arrives as one string: split it, and turn numeric items into numbers.
private func splitListParams(_ params: [FilterParam]) -> [FilterParam] {
    params.flatMap { param -> [FilterParam] in
        guard case .text(let text) = param, text.contains(",") else { return [param] }
        return text.split(separator: ",").map { piece in
            let item = piece.trimmingCharacters(in: .whitespaces)
            return Int(item).map(FilterParam.integer) ?? .text(item)
        }
    }
}

/// Colours are stored without `#`, in any case.
private func compileHexColor(_ clause: FilterClause, into sql: inout FilterSQL) {
    let params = sqlParams(clause.value).compactMap { param -> FilterParam? in
        if case .text(let text) = param { return .text(text.replacingOccurrences(of: "#", with: "").lowercased()) }
        if case .integer(let number) = param { return .text(String(number)) }
        return nil
    }
    let column = "lower(replace(coalesce(t.hex_color, ''), '#', ''))"
    switch clause.comparison {
    case .inList, .notInList:
        sql.clauses.append("\(column) \(clause.comparison.sqlOperator) (\(placeholders(params.count)))")
        sql.params += params
    case .equal, .notEqual:
        guard let first = params.first else { return }
        sql.clauses.append("\(column) \(clause.comparison.rawValue) ?")
        sql.params.append(first)
    default:
        return
    }
}

/// `bucket_id`: the Kanban column a task is in, by the column's server id.
private func compileBucket(_ clause: FilterClause, into sql: inout FilterSQL) {
    let params = splitListParams(sqlParams(clause.value))
    guard !params.isEmpty else { return }
    let any = "EXISTS (SELECT 1 FROM task_buckets tb JOIN buckets b ON b.local_id = tb.bucket_local_id "
        + "WHERE tb.task_local_id = t.local_id AND b.server_id IN (\(placeholders(params.count))))"
    switch clause.comparison {
    case .inList, .equal:
        sql.clauses.append(any)
    case .notInList, .notEqual:
        sql.clauses.append("NOT " + any)
    default:
        return
    }
    sql.params += params
}

/// `in`, `not in`, `=` and `!=` against a (NOT) EXISTS subquery that ends in a column to compare.
private func compileMembership(_ clause: FilterClause, subquery: String, into sql: inout FilterSQL) {
    let params = sqlParams(clause.value)
    switch clause.comparison {
    case .inList:
        sql.clauses.append("EXISTS (\(subquery) IN (\(placeholders(params.count))))")
        sql.params += params
    case .notInList:
        sql.clauses.append("NOT EXISTS (\(subquery) IN (\(placeholders(params.count))))")
        sql.params += params
    case .equal:
        guard let first = params.first else { return }
        sql.clauses.append("EXISTS (\(subquery) = ?)")
        sql.params.append(first)
    case .notEqual:
        guard let first = params.first else { return }
        sql.clauses.append("NOT EXISTS (\(subquery) = ?)")
        sql.params.append(first)
    default:
        return
    }
}

/// Vikunja-web saved filters store numeric project ids; hand-typed queries use titles.
/// Numbers match `server_id`, strings match `title`.
private func projectMatch(_ param: FilterParam) -> String {
    if case .text = param {
        return "p2.title = ?"
    }
    return "p2.server_id = ?"
}

private func compileProject(_ clause: FilterClause, into sql: inout FilterSQL) {
    let params = sqlParams(clause.value)
    let base = "SELECT 1 FROM projects p2 WHERE p2.local_id = t.project_local_id AND"
    switch clause.comparison {
    case .inList:
        sql.clauses.append("EXISTS (\(base) (\(params.map(projectMatch).joined(separator: " OR "))))")
        sql.params += params
    case .notInList:
        sql.clauses.append("NOT EXISTS (\(base) (\(params.map(projectMatch).joined(separator: " OR "))))")
        sql.params += params
    case .equal:
        guard let first = params.first else { return }
        sql.clauses.append("EXISTS (\(base) \(projectMatch(first)))")
        sql.params.append(first)
    case .notEqual:
        guard let first = params.first else { return }
        sql.clauses.append("NOT EXISTS (\(base) \(projectMatch(first)))")
        sql.params.append(first)
    default:
        return
    }
}

/// `created_by = alice`, `created_by in 'alice, bob'`: Vikunja matches the creator's username. Tasks keep only the
/// creator's id, so the usernames become ids through the names Cria has seen (`UserNameDirectory`) and assignee rows.
/// `like` is ignored, as on the server.
private func compileCreatedBy(_ clause: FilterClause, into sql: inout FilterSQL) {
    // A quoted list ('alice, bob') arrives as one string.
    let usernames = sqlParams(clause.value).flatMap { param -> [String] in
        if case .text(let text) = param { return text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
        if case .integer(let number) = param { return [String(number)] }
        return []
    }.filter { !$0.isEmpty }
    guard !usernames.isEmpty else { return }
    let ids = UserNameDirectory.shared.userIds(forUsernames: usernames)
    var parts = ["t.created_by_id IN (SELECT ta.user_server_id FROM task_assignees ta WHERE ta.username IN "
        + "(\(placeholders(usernames.count))))"]
    var params = usernames.map(FilterParam.text)
    if !ids.isEmpty {
        parts.insert("t.created_by_id IN (\(placeholders(ids.count)))", at: 0)
        params = ids.map(FilterParam.integer) + params
    }
    let matches = "(" + parts.joined(separator: " OR ") + ")"
    switch clause.comparison {
    case .equal, .inList:
        sql.clauses.append(matches)
    case .notEqual, .notInList:
        sql.clauses.append("(t.created_by_id IS NULL OR NOT \(matches))")
    default:
        return
    }
    sql.params += params
}
