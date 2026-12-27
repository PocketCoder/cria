import SwiftUI

extension VerticalAlignment {
    private enum RowTitleMid: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    /// The middle of a task row's title line, which the Mac's ring is centred on.
    static let rowTitleMid = VerticalAlignment(RowTitleMid.self)
}
