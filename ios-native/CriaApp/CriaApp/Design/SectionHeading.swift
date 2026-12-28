import CriaKit
import SwiftUI

/// Design system v2's section heading for task lists: the headline in semibold, in the accent (or a given tint), with
/// an optional filled symbol before it and a hairline under it. Replaces plain headline text and uppercase eyebrows in
/// lists; Settings and form sheets keep the system's section headers.
struct CriaSectionHeading<Trailing: View>: View {
    let title: String
    var systemImage: String?
    var symbolTint: Color?
    var tint: Color = Color(.primary)
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .foregroundStyle(symbolTint ?? tint)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .foregroundStyle(tint)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                trailing()
            }
            .font(Theme.headline)
            Rectangle()
                .fill(Color(.border))
                .frame(height: 1)
                .accessibilityHidden(true)
        }
        .textCase(nil)
    }
}

extension CriaSectionHeading where Trailing == EmptyView {
    init(_ title: String, systemImage: String? = nil, symbolTint: Color? = nil, tint: Color = Color(.primary)) {
        self.init(title: title, systemImage: systemImage, symbolTint: symbolTint, tint: tint) { EmptyView() }
    }
}

enum TodayGroupStyle {
    /// Today's groups: the filled marigold star on Today, the sky moon on This Evening. Overdue has no symbol.
    static func symbol(forTodayGroup key: String) -> (name: String, tint: Color)? {
        switch key {
        case "today": return ("star.fill", Color(.warning))
        case SmartViewGrouping.eveningKey: return ("moon.fill", Color(.info))
        default: return nil
        }
    }
}
