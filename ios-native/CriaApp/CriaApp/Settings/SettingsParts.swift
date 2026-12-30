import CriaKit
import SwiftUI

// The pieces every settings topic is built from. Each topic (`NewTasksSections`, `DatesTimeSections`, ...) is a list of
// sections written once: the iPhone pushes it as a `SettingsScreen`, the Mac shows it as a pane of its Settings window.

/// A row on the iPhone's first Settings screen: a line icon in an accent colour, as on Browse. Screens under it use
/// plain text rows.
struct SettingsLabel: View {
    let title: String
    let symbol: String
    let token: ThemeToken

    init(_ title: String, symbol: String, token: ThemeToken = .mutedForeground) {
        self.title = title
        self.symbol = symbol
        self.token = token
    }

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Color(token))
        }
    }
}

/// A row's title, with an optional line of help under it.
struct SettingRow: View {
    let title: String
    var help: String?

    init(_ title: String, help: String? = nil) {
        self.title = title
        self.help = help
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if let help {
                Text(help).font(Self.helpFont).foregroundStyle(Color(.mutedForeground))
            }
        }
    }

    #if os(macOS)
    private static let helpFont = Font.system(size: 12)
    #else
    private static let helpFont = Theme.caption
    #endif
}

/// A row that opens another screen, with its current value on the right: a push on the iPhone, a sheet on the Mac.
struct SettingsLinkRow<Destination: View>: View {
    let title: String
    let value: String
    /// Red title on the Mac, for a row that leads to something irreversible.
    let isDestructive: Bool
    let destination: () -> Destination

    init(
        _ title: String, value: String = "", isDestructive: Bool = false,
        @ViewBuilder destination: @escaping () -> Destination
    ) {
        self.title = title
        self.isDestructive = isDestructive
        self.value = value
        self.destination = destination
    }

    var body: some View {
        #if os(macOS)
        MacSettingsSheetLink(destination: destination) {
            HStack {
                Text(title).foregroundStyle(isDestructive ? Color(.destructive) : Color(.foreground))
                Spacer(minLength: 12)
                Text(value).foregroundStyle(Color(.mutedForeground)).lineLimit(1)
            }
        }
        #else
        NavigationLink {
            destination()
        } label: {
            LabeledContent(title, value: value)
        }
        #endif
    }
}

/// A settings screen under the first one: grouped cards, the brand's large title, and the save error if there is one.
struct SettingsScreen<Content: View>: View {
    let title: String
    let model: SettingsModel
    let content: () -> Content

    init(_ title: String, model: SettingsModel, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.model = model
        self.content = content
    }

    var body: some View {
        Form {
            SettingsLoadSection(model: model)
            content()
            SettingsErrorSection(message: model.errorMessage)
        }
        .criaSurface()
        .tint(Color(.primary))
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
    }
}

/// Shown until the first load succeeds: rows that save to the server are disabled meanwhile.
struct SettingsLoadSection: View {
    let model: SettingsModel

    var body: some View {
        if !model.loaded {
            Section {
                if let error = model.loadError {
                    Text("Couldn\u{2019}t load your settings: \(error)").foregroundStyle(Color(.destructive))
                    Button("Retry") { Task { await model.load() } }
                } else {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Loading settings\u{2026}").foregroundStyle(Color(.mutedForeground))
                    }
                }
            }
        }
    }
}

struct SettingsErrorSection: View {
    let message: String?

    var body: some View {
        if let message {
            Section { Text(message).foregroundStyle(Color(.destructive)) }
        }
    }
}

/// A share link has no account of its own, so the account screens are left out.
struct LinkShareNotice: View {
    var body: some View {
        Section {
            Label("Signed in with a share link", systemImage: "link").font(Theme.rowTitle)
        } footer: {
            Text("Only the shared project is available. Account settings need a full sign-in.")
        }
    }
}
