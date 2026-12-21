import CriaKit
import SwiftUI

/// The Gantt's "No dates" mode: one row per task without dates and a column per day for the next two weeks. One tap
/// on a day schedules the task on it. Rows stay until the mode closes, so a slip can be taken back with the row's Undo.
struct GanttTriage: View {
    let services: AppServices
    /// The undated tasks when the mode opened. Taken once, so a dated row does not jump away under the pointer.
    let nodes: [GanttNode]
    let today: Int
    let onClose: () -> Void
    /// The day each row was given, and the step that takes it back to no dates (the first one, if picked twice).
    @State private var picked: [String: Int] = [:]
    @State private var steps: [String: TaskUndoStep] = [:]
    @State private var failure: String?
    @State private var picks = 0

    private static let days = 14
    private static let cell: Double = 44
    #if os(macOS)
    private static let nameWidth: Double = 220
    #else
    private static let nameWidth: Double = 150
    #endif

    private var left: Int { nodes.count - picked.count }
    private var dayList: [Int] { Array(today..<(today + Self.days)) }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView(.vertical) {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Pick a day for each")
                            .font(Theme.caption.weight(.semibold))
                            .frame(height: Self.cell)
                        ForEach(nodes, id: \.taskLocalId) { node in nameCell(node) }
                    }
                    .frame(width: Self.nameWidth, alignment: .leading)
                    .padding(.leading, 16)
                    ScrollView(.horizontal) {
                        VStack(spacing: 0) {
                            HStack(spacing: 0) { ForEach(dayList, id: \.self) { dayHeader($0) } }
                            ForEach(nodes, id: \.taskLocalId) { node in
                                HStack(spacing: 0) { ForEach(dayList, id: \.self) { slot(node, day: $0) } }
                            }
                        }
                    }
                    .scrollIndicators(Theme.horizontalScrollIndicators)
                }
            }
        }
        .background(Color(.background))
        .sensoryFeedback(.selection, trigger: picks)
        .alert("Couldn’t set the date", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("No dates").font(Theme.headline)
                Text(left == 0 ? "Every task has a date" : "\(left) of \(nodes.count) still without a date")
                    .font(Theme.caption)
                    .foregroundStyle(Color(.mutedForeground))
            }
            Spacer()
            Button("Done", action: onClose)
                .buttonStyle(.borderedProminent)
                .macPointer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func nameCell(_ node: GanttNode) -> some View {
        let isDated = picked[node.taskLocalId] != nil
        return HStack(spacing: 6) {
            Text(node.title)
                .font(Theme.rowSubtitle)
                .lineLimit(1)
                .foregroundStyle(isDated ? Color(.mutedForeground) : Color(.foreground))
            Spacer(minLength: 4)
            if isDated {
                Button("Undo") { takeBack(node) }
                    .font(Theme.chip)
                    .buttonStyle(.borderless)
                    .macPointer()
                    .accessibilityLabel("Undo the date for \(node.title)")
            }
        }
        .padding(.leading, Double(min(node.indentLevel, 4)) * 12)
        .padding(.trailing, 8)
        .frame(height: Self.cell)
        .overlay(alignment: .top) { Divider() }
    }

    private func dayHeader(_ day: Int) -> some View {
        let date = GanttFilters.date(forDay: day)
        let isToday = day == today
        return VStack(spacing: 0) {
            Text(date, format: .dateTime.weekday(.abbreviated)).font(.caption)
            Text(date, format: .dateTime.day()).font(Theme.caption.weight(.semibold))
        }
        .foregroundStyle(isToday ? Color(.primary) : Color(.foreground))
        .frame(width: Self.cell, height: Self.cell)
    }

    private func slot(_ node: GanttNode, day: Int) -> some View {
        let isSet = picked[node.taskLocalId] == day
        return Button { pick(node, day: day) } label: {
            ZStack {
                if isSet {
                    RoundedRectangle(cornerRadius: Theme.controlRadius).fill(Color(.primary)).padding(.horizontal, 3).padding(.vertical, 10)
                } else {
                    Circle().fill(Color(.mutedForeground).opacity(0.35)).frame(width: 8, height: 8)
                }
            }
            .frame(width: Self.cell, height: Self.cell)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
        .overlay(alignment: .top) { Divider() }
        .accessibilityLabel(Text("\(node.title), \(GanttFilters.date(forDay: day).formatted(.dateTime.weekday(.wide).day().month(.wide)))"))
        .accessibilityAddTraits(isSet ? .isSelected : [])
    }

    /// Sets the task's start and end to `day`. The first pick's undo step is kept, so Undo goes back to no dates.
    private func pick(_ node: GanttNode, day: Int) {
        let id = node.taskLocalId
        guard picked[id] != day else { return }
        do {
            let step = try services.store.setGanttDatesUndoable(taskLocalId: id, start: day, end: day)
            if steps[id] == nil { steps[id] = step }
            picked[id] = day
            picks += 1
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }

    private func takeBack(_ node: GanttNode) {
        let id = node.taskLocalId
        guard let step = steps[id] else { return }
        do {
            _ = try services.store.undo(step)
            steps[id] = nil
            picked[id] = nil
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }
}
